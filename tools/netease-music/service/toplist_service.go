package service

import (
	"github.com/go-musicfox/netease-music/util"
)

type ToplistService struct {
}

func (service *ToplistService) Toplist() (float64, []byte) {

	// The linuxapi forwarder now returns 502; the plain endpoint still
	// returns the same {"code":200,"list":[...]} response.
	options := &util.Options{}
	data := make(map[string]string)

	code, reBody, _ := util.CreateRequest("POST", `https://music.163.com/api/toplist`, data, options)

	return code, reBody
}
