package proto

// Generate Wayland wire protocol bindings from XML specifications:
//
//go:generate go run github.com/duxlabs-dev/dux-go/cmd/go-wayland-scanner -i xml/wlr-screencopy-unstable-v1.xml -o wlr_screencopy/screencopy.go -pkg wlr_screencopy
