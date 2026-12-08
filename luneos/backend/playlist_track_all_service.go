package service

import (
	"encoding/json"
	"strconv"
	"strings"
	"sync"

	"github.com/buger/jsonparser"
)

type PlaylistTrackAllService struct {
	Id string `json:"id" form:"id"`
	S  string `json:"s" form:"s"`
}

func (service *PlaylistTrackAllService) AllTracks() (float64, []byte) {
	detail := PlaylistDetailService{Id: service.Id, S: service.S}
	code, body := detail.PlaylistDetail()
	if code != 200 {
		return code, body
	}
	return loadPlaylistTracks(body, func(ids string) (float64, []byte) {
		details := SongDetailService{Ids: ids}
		return details.SongDetail()
	})
}

func loadPlaylistTracks(body []byte, fetch func(string) (float64, []byte)) (float64, []byte) {
	var trackIDs []int64
	_, err := jsonparser.ArrayEach(body, func(value []byte, dataType jsonparser.ValueType, offset int, err error) {
		if trackID, err := jsonparser.GetInt(value, "id"); err == nil {
			trackIDs = append(trackIDs, trackID)
		}
	}, "playlist", "trackIds")
	if err != nil || len(trackIDs) == 0 {
		return 200, body
	}

	type batchResult struct {
		code  float64
		songs []json.RawMessage
	}
	const batchSize = 500
	batches := make([]batchResult, (len(trackIDs)+batchSize-1)/batchSize)
	var workers sync.WaitGroup
	for batch := range batches {
		start := batch * batchSize
		end := start + batchSize
		if end > len(trackIDs) {
			end = len(trackIDs)
		}
		ids := make([]string, end-start)
		for index, trackID := range trackIDs[start:end] {
			ids[index] = strconv.FormatInt(trackID, 10)
		}
		workers.Add(1)
		go func(batch int, ids string) {
			defer workers.Done()
			code, response := fetch(ids)
			batches[batch].code = code
			if code != 200 {
				return
			}
			songs, dataType, _, err := jsonparser.Get(response, "songs")
			if err != nil || dataType != jsonparser.Array || json.Unmarshal(songs, &batches[batch].songs) != nil || len(batches[batch].songs) == 0 {
				batches[batch].code = 502
			}
		}(batch, strings.Join(ids, ","))
	}
	workers.Wait()

	var songs []json.RawMessage
	for _, batch := range batches {
		if batch.code != 200 {
			var preview []json.RawMessage
			tracks, _, _, err := jsonparser.Get(body, "playlist", "tracks")
			if err == nil && json.Unmarshal(tracks, &preview) == nil && len(preview) > 0 {
				return 200, body
			}
			if batch.code == 0 {
				return 502, body
			}
			return batch.code, body
		}
		songs = append(songs, batch.songs...)
	}
	tracks, err := json.Marshal(songs)
	if err != nil {
		return 502, body
	}
	result, err := jsonparser.Set(body, tracks, "playlist", "tracks")
	if err != nil {
		return 502, body
	}
	return 200, result
}
