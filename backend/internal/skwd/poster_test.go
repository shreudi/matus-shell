package skwd

import (
	"path/filepath"
	"testing"

	"matus/internal/common"
)

func TestPosterPath(t *testing.T) {
	posterDir := "/var/cache/matushell/posters"
	cases := []struct {
		name string
		src  string
		want string
	}{
		{
			name: "plain path",
			src:  "/home/user/Pictures/wallpaper.mp4",
			want: filepath.Join(posterDir, common.HashPath("/home/user/Pictures/wallpaper.mp4")+"_poster.jpg"),
		},
		{
			name: "file:// prefix normalized",
			src:  "file:///home/user/Pictures/wallpaper.mp4",
			want: filepath.Join(posterDir, common.HashPath("/home/user/Pictures/wallpaper.mp4")+"_poster.jpg"),
		},
		{
			name: "percent-encoded path normalized",
			src:  "file:///home/user/Pictures/my%20wallpaper.mp4",
			want: filepath.Join(posterDir, common.HashPath("/home/user/Pictures/my wallpaper.mp4")+"_poster.jpg"),
		},
	}

	for _, tc := range cases {
		t.Run(tc.name, func(t *testing.T) {
			if got := PosterPath(posterDir, tc.src); got != tc.want {
				t.Errorf("PosterPath(%q, %q) = %q, want %q", posterDir, tc.src, got, tc.want)
			}
		})
	}
}
