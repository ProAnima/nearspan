package servercli

import (
	"bytes"
	"context"
	"encoding/json"
	"errors"
	"io"
	"io/fs"
	"net"
	"net/http"
	"strconv"
	"time"

	"github.com/ProAnima/nearspan/core/access"
)

// client calls the running service's local API. The access file is read at
// every call: a service that restarted has another token.
type client struct {
	files []string
	http  *http.Client
}

// refusal is an answer of the service that is not a success.
type refusal struct {
	status  int
	code    string
	message string
}

func (e *refusal) Error() string {
	if e.message == "" {
		return "the service refused: " + http.StatusText(e.status)
	}
	return e.message
}

var (
	errNotRunning = errors.New("the Nearspan service is not running on this machine")
	errNotRoot    = errors.New("run this command as root")
)

func newClient(files []string) *client {
	return &client{files: files, http: &http.Client{
		// The service never redirects, and the token goes nowhere else.
		CheckRedirect: func(*http.Request, []*http.Request) error { return http.ErrUseLastResponse },
		Transport:     &http.Transport{Proxy: nil, DisableKeepAlives: true},
	}}
}

func (c *client) access() (access.File, error) {
	err := errNotRunning
	for _, path := range c.files {
		f, rerr := access.Read(path)
		if rerr == nil {
			return f, nil
		}
		if errors.Is(rerr, fs.ErrPermission) {
			err = errNotRoot
		}
	}
	return access.File{}, err
}

// call sends one request; the answer is decoded into out, if given.
func (c *client) call(ctx context.Context, timeout time.Duration, method, path string, body, out any) error {
	file, err := c.access()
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
	callCtx, cancel := context.WithTimeout(ctx, timeout)
	defer cancel()
	base := "http://" + net.JoinHostPort("127.0.0.1", strconv.Itoa(file.Port))
	req, err := http.NewRequestWithContext(callCtx, method, base+path, reader)
	if err != nil {
		return err
	}
	req.Header.Set("Authorization", "Bearer "+file.Token)
	resp, err := c.http.Do(req)
	if err != nil {
		switch {
		case ctx.Err() != nil:
			return ctx.Err()
		case callCtx.Err() != nil:
			return errors.New("the Nearspan service did not answer in time; look at `nearspan-core status` before trying again")
		}
		return errNotRunning
	}
	defer resp.Body.Close()
	data, err := io.ReadAll(io.LimitReader(resp.Body, 8<<20))
	if err != nil {
		return errNotRunning
	}
	if resp.StatusCode/100 != 2 {
		var e struct {
			Error string `json:"error"`
			Code  string `json:"code"`
		}
		_ = json.Unmarshal(data, &e)
		if resp.StatusCode == http.StatusUnauthorized && e.Code == "" {
			// The token of a service that has just been restarted.
			return errNotRunning
		}
		return &refusal{status: resp.StatusCode, code: e.Code, message: e.Error}
	}
	if out == nil {
		return nil
	}
	return json.Unmarshal(data, out)
}

// quick is how long a question to the service may take.
const quick = 10 * time.Second

func (c *client) get(ctx context.Context, path string, out any) error {
	return c.call(ctx, quick, http.MethodGet, path, nil, out)
}
