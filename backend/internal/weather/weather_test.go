package weather

import (
	"encoding/json"
	"os"
	"path/filepath"
	"testing"
	"time"
)

func TestGetIcon(t *testing.T) {
	tests := []struct {
		code  int
		isDay bool
		want  string
	}{
		{0, true, "clear_day"},
		{0, false, "clear_night"},
		{2, true, "partly_cloudy_day"},
		{2, false, "partly_cloudy_night"},
		{3, true, "cloud"},
		{3, false, "cloud"},
		{61, true, "rainy"},
		{95, true, "thunderstorm"},
		{999, true, "air"},
	}

	for _, tc := range tests {
		got := GetIcon(tc.code, tc.isDay)
		if got != tc.want {
			t.Errorf("GetIcon(%d, %v) = %q; want %q", tc.code, tc.isDay, got, tc.want)
		}
	}
}

func TestGetCondition(t *testing.T) {
	if got := GetCondition(0); got != "Clear" {
		t.Errorf("GetCondition(0) = %q; want %q", got, "Clear")
	}
	if got := GetCondition(61); got != "Light rain" {
		t.Errorf("GetCondition(61) = %q; want %q", got, "Light rain")
	}
	if got := GetCondition(999); got != "Unknown" {
		t.Errorf("GetCondition(999) = %q; want %q", got, "Unknown")
	}
}

func TestIsoTime(t *testing.T) {
	if got := isoTime("2026-09-21T14:30"); got != "14:30" {
		t.Errorf("isoTime(\"2026-09-21T14:30\") = %q; want %q", got, "14:30")
	}
	if got := isoTime("short"); got != "--" {
		t.Errorf("isoTime(\"short\") = %q; want %q", got, "--")
	}
}

func TestCacheSaveAndLoad(t *testing.T) {
	tmpDir := t.TempDir()
	cachePath := filepath.Join(tmpDir, "weather.json")

	s := &Service{
		cachePath: cachePath,
	}

	testTime := time.Now().Add(-2 * time.Hour).Truncate(time.Second)
	data := WeatherData{
		Temperature:       "18°C",
		Location:          "London",
		Condition:         "Partly cloudy",
		FetchedAt:         testTime.Unix(),
		RequestedLocation: "London",
	}

	s.saveCache(data)

	// Verify file exists and content matches
	s2 := &Service{
		cachePath: cachePath,
	}
	s2.loadCache()

	s2.mu.RLock()
	loadedData := s2.lastData
	loadedLoc := s2.lastLocation
	loadedFetch := s2.lastFetch
	s2.mu.RUnlock()

	if loadedData.Temperature != "18°C" {
		t.Errorf("loaded Temperature = %q; want \"18°C\"", loadedData.Temperature)
	}
	if loadedLoc != "London" {
		t.Errorf("loaded Location = %q; want \"London\"", loadedLoc)
	}
	if loadedFetch.Unix() != testTime.Unix() {
		t.Errorf("loaded lastFetch = %v; want %v", loadedFetch.Unix(), testTime.Unix())
	}
	if time.Since(loadedFetch) < refreshInterval {
		t.Errorf("expected 2-hour old cache to be stale (>= %v), but got %v", refreshInterval, time.Since(loadedFetch))
	}
}

func TestFreshCacheReturnsEarlyWhenNotForced(t *testing.T) {
	tmpDir := t.TempDir()
	cachePath := filepath.Join(tmpDir, "weather.json")

	s := &Service{
		cachePath: cachePath,
	}

	freshTime := time.Now().Add(-5 * time.Minute)
	s.lastData = WeatherData{
		Temperature:       "22°C",
		Location:          "Tokyo",
		FetchedAt:         freshTime.Unix(),
		RequestedLocation: "Tokyo",
	}
	s.lastLocation = "Tokyo"
	s.lastFetch = freshTime

	// Fetch with force = false on fresh cache should return the cached data without making HTTP calls
	res, err := s.Fetch("Tokyo", false)
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	if res.Temperature != "22°C" {
		t.Errorf("res.Temperature = %q; want \"22°C\"", res.Temperature)
	}
}

func TestLegacyCacheModTimeFallback(t *testing.T) {
	tmpDir := t.TempDir()
	cachePath := filepath.Join(tmpDir, "weather.json")

	// Save legacy cache without fetchedAt
	legacy := WeatherData{
		Temperature: "15°C",
		Location:    "Berlin",
	}
	bytes, _ := json.Marshal(legacy)
	_ = os.WriteFile(cachePath, bytes, 0644)

	s := &Service{
		cachePath: cachePath,
	}
	s.loadCache()

	s.mu.RLock()
	defer s.mu.RUnlock()
	if s.lastData.Temperature != "15°C" {
		t.Errorf("Temperature = %q; want \"15°C\"", s.lastData.Temperature)
	}
	if s.lastFetch.IsZero() {
		t.Error("expected lastFetch to be set from file ModTime when FetchedAt is 0")
	}
}
