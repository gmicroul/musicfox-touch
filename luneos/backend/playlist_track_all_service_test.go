package service

import (
	"bytes"
	"encoding/json"
	"fmt"
	"sync/atomic"
	"testing"

	"github.com/buger/jsonparser"
)

func playlistFixture(count int, preview bool) []byte {
	ids := make([]map[string]int64, count)
	for index := range ids {
		ids[index] = map[string]int64{"id": int64(index + 1000000)}
	}
	tracks := []map[string]int64{}
	if preview {
		tracks = append(tracks, map[string]int64{"id": 1000000})
	}
	body, _ := json.Marshal(map[string]interface{}{
		"code": 200,
		"playlist": map[string]interface{}{
			"id": 19723756, "name": "Chart", "trackCount": count,
			"trackIds": ids, "tracks": tracks,
		},
	})
	return body
}

func TestLuneOSPlaylistTrackBatches(t *testing.T) {
	for _, count := range []int{1, 96, 100, 499, 500, 501, 1000, 1001} {
		t.Run(fmt.Sprint(count), func(t *testing.T) {
			var calls atomic.Int32
			code, body := loadPlaylistTracks(playlistFixture(count, true), func(ids string) (float64, []byte) {
				calls.Add(1)
				var trackIDs []int64
				if err := json.Unmarshal([]byte("["+ids+"]"), &trackIDs); err != nil {
					t.Errorf("invalid song ID batch %q: %v", ids, err)
					return 502, nil
				}
				if len(trackIDs) == 0 || len(trackIDs) > 500 {
					t.Errorf("invalid batch length: %d", len(trackIDs))
					return 502, nil
				}
				songs := make([]map[string]int64, len(trackIDs))
				for index, trackID := range trackIDs {
					songs[index] = map[string]int64{"id": trackID}
				}
				response, _ := json.Marshal(map[string]interface{}{"code": 200, "songs": songs})
				return 200, response
			})
			if code != 200 || !json.Valid(body) {
				t.Fatalf("invalid response: code=%v body=%s", code, body)
			}
			if expected := int32((count + 499) / 500); calls.Load() != expected {
				t.Errorf("batch count: got %d, want %d", calls.Load(), expected)
			}
			var result struct {
				Playlist struct {
					Name       string
					TrackCount int
					Tracks     []struct{ ID int64 }
				}
			}
			if err := json.Unmarshal(body, &result); err != nil {
				t.Fatal(err)
			}
			if result.Playlist.Name != "Chart" || result.Playlist.TrackCount != count || len(result.Playlist.Tracks) != count {
				t.Fatalf("playlist metadata or song count changed: %+v", result)
			}
			for index, track := range result.Playlist.Tracks {
				if track.ID != int64(index+1000000) {
					t.Errorf("song order at %d: got %d", index, track.ID)
				}
			}
		})
	}
}

func TestLuneOSPlaylistTrackFailure(t *testing.T) {
	failures := []struct {
		name     string
		code     float64
		body     string
		expected float64
	}{
		{"api-error", 403, `{"code":403}`, 403},
		{"network-error", 0, "", 502},
		{"empty-songs", 200, `{"code":200,"songs":[]}`, 502},
		{"null-songs", 200, `{"code":200,"songs":null}`, 502},
		{"missing-songs", 200, `{"code":200}`, 502},
		{"invalid-songs", 200, `{"code":200,"songs":{}}`, 502},
		{"invalid-json", 200, `{"songs":[`, 502},
	}
	for _, failure := range failures {
		for _, preview := range []bool{false, true} {
			t.Run(fmt.Sprintf("%s/preview=%t", failure.name, preview), func(t *testing.T) {
				original := playlistFixture(501, preview)
				code, body := loadPlaylistTracks(original, func(ids string) (float64, []byte) {
					if ids == "1000500" {
						return failure.code, []byte(failure.body)
					}
					return 200, []byte(`{"code":200,"songs":[{"id":1000000}]}`)
				})
				expected := failure.expected
				if preview {
					expected = 200
				}
				if code != expected {
					t.Errorf("status: got %v, want %v", code, expected)
				}
				if !bytes.Equal(body, original) {
					t.Errorf("a failed batch erased or changed the available playlist: %s", body)
				}
			})
		}
	}
}

func TestLuneOSEmptyPlaylist(t *testing.T) {
	original := playlistFixture(0, false)
	code, body := loadPlaylistTracks(original, func(ids string) (float64, []byte) {
		t.Errorf("unexpected song request for empty playlist: %q", ids)
		return 502, nil
	})
	if code != 200 || !bytes.Equal(body, original) {
		t.Fatalf("empty playlist changed: code=%v body=%s", code, body)
	}
	tracks, _, _, err := jsonparser.Get(body, "playlist", "tracks")
	if err != nil || string(tracks) != "[]" {
		t.Fatalf("empty songs must remain an array: %s", tracks)
	}
}
