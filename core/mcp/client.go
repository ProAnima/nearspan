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
	"os"
	"regexp"
	"slices"
	"strings"
	"time"
)

// Client calls the running core's local API on loopback with its bearer
// token. The token is read from its file on every call: the core writes a
// fresh one at each start.
type Client struct {
	base       string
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

// NewClient returns a client of the core at addr (host:port), which must be
// a loopback address: the token never leaves this computer. The token is
// read from the first of tokenFiles that exists (the installed service's,
// then a development core's).
func NewClient(addr string, tokenFiles ...string) (*Client, error) {
	host, port, err := net.SplitHostPort(addr)
	if err != nil || port == "" {
		return nil, fmt.Errorf("the core's address %q is not host:port", addr)
	}
	if !loopback(host) {
		return nil, fmt.Errorf("the core's address %q is not on this computer (loopback only)", addr)
	}
	if len(tokenFiles) == 0 || slices.Contains(tokenFiles, "") {
		return nil, errors.New("the core's token file is not known")
	}
	return &Client{
		base:       "http://" + net.JoinHostPort(host, port),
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

func (c *Client) token() (string, error) {
	var (
		data []byte
		err  error
	)
	for _, f := range c.tokenFiles {
		if data, err = os.ReadFile(f); err == nil {
			break
		}
	}
	if err != nil {
		return "", errors.New("cannot read the Nearspan core's API token: the core is not running here, " +
			"or this account may not read it")
	}
	return strings.TrimSpace(string(data)), nil
}

// do sends one request; body (if any) goes as JSON, the answer is decoded
// into out (if not nil).
func (c *Client) do(ctx context.Context, method, path string, body, out any) error {
	token, err := c.token()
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
	req, err := http.NewRequestWithContext(callCtx, method, c.base+path, reader)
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
