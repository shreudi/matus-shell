package skwd

import "testing"

func TestIsAnimated(t *testing.T) {
	cases := []struct {
		path string
		want bool
	}{
		{"/home/user/wall.mp4", true},
		{"/home/user/wall.MKV", true},
		{"/home/user/wall.gif", true},
		{"/home/user/wall.webm", true},
		{"/home/user/wall.m4v", true},
		{"/home/user/wall.mov", true},
		{"/home/user/wall.avi", true},
		{"/home/user/wall.jpg", false},
		{"/home/user/wall.png", false},
		{"/home/user/wall.webp", false},
		{"/home/user/wall", false},
		{"/home/user/wall.MP4.PNG", false},
	}
	for _, c := range cases {
		if got := IsAnimated(c.path); got != c.want {
			t.Errorf("IsAnimated(%q) = %v, want %v", c.path, got, c.want)
		}
	}
}
