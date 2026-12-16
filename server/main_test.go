package main

import (
	"bytes"
	"log"
	"net/http/httptest"
	"net/url"
	"os"
	"path/filepath"
	"runtime"
	"strings"
	"testing"
)

func TestSharedVideoURL(t *testing.T) {
	const want = "https://youtu.be/B1JRIZ_if3E"
	const shared = want + "?si=ofMiIRJ1Dr3K2neJ"
	for _, input := range []string{
		shared, "<" + shared + ">", "[" + shared + "](" + shared + " \"" + shared + "\")",
		"[곡 제목](" + want + ")", "youtu.be/B1JRIZ_if3E#t=40",
		"https://www.youtube.com/watch?feature=shared&v=B1JRIZ_if3E&t=5",
		"https://music.youtube.com/watch?v=B1JRIZ_if3E#t=20",
		"https://m.youtube.com/shorts/B1JRIZ_if3E?si=abc",
		"https://youtube.com/live/B1JRIZ_if3E?feature=share",
		"https://www.youtube.com/embed/B1JRIZ_if3E?start=30",
	} {
		req := httptest.NewRequest("GET", "/process?q="+url.QueryEscape(input), nil)
		u := parseYouTubeURL(req.URL.Query().Get("q"))
		if u == nil || videoURL(extractVideoID(u)) != want {
			t.Errorf("failed to normalize %q", input)
		}
	}
	for _, input := range []string{"노래 제목", "https://notyoutube.com/watch?v=B1JRIZ_if3E"} {
		if parseYouTubeURL(input) != nil {
			t.Errorf("unexpected YouTube link: %q", input)
		}
	}
}

func TestProcessLinkPriority(t *testing.T) {
	for input, want := range map[string]string{
		"https://youtu.be/B1JRIZ_if3E?list=short&start_radio=1": "start_radio",
		"https://youtube.com/watch?v=B1JRIZ_if3E&list=short":    "잘못된 플레이리스트",
		"https://youtu.be/invalid?si=abc":                       "잘못된 YouTube",
	} {
		rec := httptest.NewRecorder()
		handleProcess(rec, httptest.NewRequest("GET", "/process?q="+url.QueryEscape(input), nil))
		if !strings.Contains(rec.Body.String(), want) {
			t.Errorf("%s: %s", input, rec.Body.String())
		}
	}
}

func TestDownloadFallback(t *testing.T) {
	dir := t.TempDir()
	name := "yt-dlp"
	script := "#!/bin/sh\necho \"$@\" >> calls\necho warning >&2\nexit 1\n"
	if runtime.GOOS == "windows" {
		name += ".cmd"
		script = "@echo off\r\necho %*>>calls\r\necho warning 1>&2\r\nexit /b 1\r\n"
	}
	if err := os.WriteFile(filepath.Join(dir, name), []byte(script), 0755); err != nil {
		t.Fatal(err)
	}
	t.Chdir(dir)
	t.Setenv("PATH", dir)
	var logs bytes.Buffer
	defer log.SetOutput(log.Writer())
	log.SetOutput(&logs)
	const link = "https://youtu.be/B1JRIZ_if3E"
	if err := downloadOpus(link, "test.opus"); err == nil {
		t.Fatal("expected failure")
	}
	data, err := os.ReadFile("calls")
	if err != nil {
		t.Fatal(err, logs.String())
	}
	calls := strings.Split(strings.TrimSpace(string(data)), "\n")
	if len(calls) != 4 || strings.Count(logs.String(), "warning") != 4 {
		t.Fatalf("calls: %q, logs: %s", calls, logs.String())
	}
	for i, client := range []string{"", "android", "ios", "web"} {
		call := strings.TrimSpace(calls[i])
		if strings.Contains(call, "--no-warnings") || !strings.HasSuffix(call, link) ||
			(client == "" && strings.Contains(call, "--extractor-args")) ||
			(client != "" && !strings.Contains(call, "youtube:player_client="+client)) {
			t.Errorf("unexpected call %d: %s", i, call)
		}
	}
}
