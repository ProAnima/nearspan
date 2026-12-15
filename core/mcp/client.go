package mcp

import (
	"bytes"
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"net"
	"net/http"
	"regexp"
	"slices"
	"strconv"
	"strings"
	"time"

	"github.com/ProAnima/nearspan/core/access"
)

// Client calls the running core's local API on loopback with its bearer
// token. The access file (the port and the token) is read on every call:
// the core issues a new token at each start, and may listen on another
// port when its own was taken.
type Client struct {
	// host is the API's loopback host; port, when not 0, overrides the
	// access file's.
	host       string
	port       int
	tokenFiles []string
	http       *http.Client
	// readTimeout bounds a GET, writeTimeout a change: requests are served
	// one at a time, so a core that hangs must not hold the next ones (a ping
	// among them) for long. A change gets the app's own limit, so a slow but
	// working apply is not reported as a failure.
	readTimeout, writeTimeout time.Duration
}

// maxAnswer is the largest API answer read.
const maxAnswer = 8 << 20

// NewClient returns a client of the core. addr (host:port) overrides where
// the API is and must be a loopback address: the token never leaves this
// computer; "" takes the port from the access file, on 127.0.0.1. The port
// and the token are read from the first of tokenFiles that exists (the
// caller's own file of the installed service, then a development core's);
// a file of a core up to 0.5 holds the token only, its port is 47321.
func NewClient(addr string, tokenFiles ...string) (*Client, error) {
	host, port := "127.0.0.1", 0
	if addr != "" {
		h, p, err := net.SplitHostPort(addr)
		n, perr := strconv.Atoi(p)
		if err != nil || perr != nil || n < 1 || n > 65535 {
			return nil, fmt.Errorf("the core's address %q is not host:port", addr)
		}
		if !loopback(h) {
			return nil, fmt.Errorf("the core's address %q is not on this computer (loopback only)", addr)
		}
		host, port = h, n
	}
	if len(tokenFiles) == 0 || slices.Contains(tokenFiles, "") {
		return nil, errors.New("the core's token file is not known")
	}
	return &Client{
		host:       host,
		port:       port,
		tokenFiles: tokenFiles,
		http: &http.Client{
			// The core never redirects; a redirect would only carry the token
			// elsewhere.
			CheckRedirect: func(*http.Request, []*http.Request) error { return http.ErrUseLastResponse },
		},
		readTimeout:  10 * time.Second,
		writeTimeout: 35 * time.Second,
	}, nil
}

func loopback(host string) bool {
	if strings.EqualFold(host, "localhost") {
		return true
	}
	ip := net.ParseIP(host)
	return ip != nil && ip.IsLoopback()
}

// apiError is a refusal of the core, with its machine code.
type apiError struct {
	Status  int
	Code    string
	Message string
}

func (e *apiError) Error() string {
	msg := e.Message
	if msg == "" {
		msg = http.StatusText(e.Status)
	}
	if e.Code != "" {
		return fmt.Sprintf("Nearspan refused: %s (%s)", msg, e.Code)
	}
	return "Nearspan refused: " + msg
}

// errCoreDown: the core is not running or not reachable.
var errCoreDown = errors.New("the Nearspan core is not running on this computer (its local API did not answer); " +
	"the person can start the Nearspan app or service")

// access reads the API's address and the token from the first access file
// there is.
func (c *Client) access() (base, token string, err error) {
	for _, path := range c.tokenFiles {
		f, err := access.Read(path)
		if err != nil {
			continue
		}
		port := f.Port
		if c.port != 0 {
			port = c.port
		}
		return "http://" + net.JoinHostPort(c.host, strconv.Itoa(port)), f.Token, nil
	}
	return "", "", errors.New("cannot read the Nearspan core's API token: the core is not running here, " +
		"or this account may not read it")
}

// do sends one request; body (if any) goes as JSON, the answer is decoded
// into out (if not nil).
func (c *Client) do(ctx context.Context, method, path string, body, out any) error {
	base, token, err := c.access()
	if err != nil {
		return err
	}
	var reader io.Reader
	if body != nil {
		data, err := json.Marshal(body)
		if err != nil {
			return err
		}
		reader = bytes.NewReader(data)
	}
	limit := c.writeTimeout
	if method == http.MethodGet {
		limit = c.readTimeout
	}
	callCtx, cancel := context.WithTimeout(ctx, limit)
	defer cancel()
	req, err := http.NewRequestWithContext(callCtx, method, base+path, reader)
	if err != nil {
		return err
	}
	req.Header.Set("Authorization", "Bearer "+token)
	if body != nil {
		req.Header.Set("Content-Type", "application/json")
	}
	resp, err := c.http.Do(req)
	if err != nil {
		return c.failed(ctx, callCtx, limit)
	}
	defer resp.Body.Close()
	data, err := io.ReadAll(io.LimitReader(resp.Body, maxAnswer))
	if err != nil {
		return c.failed(ctx, callCtx, limit)
	}
	if resp.StatusCode/100 != 2 {
		var e struct {
			Error string `json:"error"`
			Code  string `json:"code"`
		}
		_ = json.Unmarshal(data, &e)
		if resp.StatusCode == http.StatusUnauthorized {
			e.Error = "the core did not accept its token (it may have just restarted); try again"
		}
		if e.Code == "admin_required" {
			e.Error = "only an administrator of this computer may do this; the person can do it in the Nearspan app " +
				"signed in as an administrator"
		}
		return &apiError{Status: resp.StatusCode, Code: clip(e.Code, 64), Message: clip(redact(e.Error), 500)}
	}
	if out == nil {
		return nil
	}
	if err := json.Unmarshal(data, out); err != nil {
		return errors.New("the Nearspan core answered something this server does not understand")
	}
	return nil
}

// failed says why a call got no answer: the caller gave up, the core took too
// long, or it is not there.
func (c *Client) failed(ctx, callCtx context.Context, limit time.Duration) error {
	if ctx.Err() != nil {
		return ctx.Err()
	}
	if callCtx.Err() != nil {
		return fmt.Errorf("the Nearspan core did not answer within %s; a change may still take effect: "+
			"look again before repeating it", limit)
	}
	return errCoreDown
}

// linkPattern finds anything shaped like a link (scheme://...): a route's
// link carries its server's secret, a subscription's URL its token.
var linkPattern = regexp.MustCompile(`[A-Za-z][A-Za-z0-9+.\-]*://[^\s"'<>]+`)

// redact hides links in text that may quote one (errors of the core and of
// sing-box).
func redact(s string) string {
	return linkPattern.ReplaceAllString(s, "<link hidden>")
}
