package weather

import (
	"context"
	"encoding/json"
	"fmt"
	"math"
	"net"
	"net/http"
	"net/url"
	"os"
	"path/filepath"
	"strconv"
	"strings"
	"sync"
	"time"

	"matus/internal/logger"
	"matus/internal/server"
)

const (
	defaultTimeout   = 10 * time.Second
	refreshInterval  = 30 * time.Minute
	geocodingAPI     = "https://geocoding-api.open-meteo.com/v1/search"
	forecastAPI      = "https://api.open-meteo.com/v1/forecast"
	ipDetectAPI      = "http://ip-api.com/json?fields=status,message,city,lat,lon"
	defaultUserAgent = "matushell (Matushell Desktop Shell)"
)

// WMO weather code -> Material Symbols icon name
var wmoIcons = map[int]string{
	0:  "clear_day",
	1:  "clear_day",
	2:  "partly_cloudy_day",
	3:  "cloud",
	45: "foggy",
	48: "foggy",
	51: "rainy",
	53: "rainy",
	55: "rainy",
	56: "rainy",
	57: "rainy",
	61: "rainy",
	63: "rainy",
	65: "rainy",
	66: "rainy",
	67: "rainy",
	71: "cloudy_snowing",
	73: "cloudy_snowing",
	75: "snowing_heavy",
	77: "cloudy_snowing",
	80: "rainy",
	81: "rainy",
	82: "rainy",
	85: "cloudy_snowing",
	86: "snowing_heavy",
	95: "thunderstorm",
	96: "thunderstorm",
	99: "thunderstorm",
}

// WMO weather code -> human readable condition
var wmoConditions = map[int]string{
	0:  "Clear",
	1:  "Clear",
	2:  "Partly cloudy",
	3:  "Overcast",
	45: "Fog",
	48: "Fog",
	51: "Drizzle",
	53: "Drizzle",
	55: "Drizzle",
	56: "Freezing drizzle",
	57: "Freezing drizzle",
	61: "Light rain",
	63: "Rain",
	65: "Heavy rain",
	66: "Light rain",
	67: "Heavy rain",
	71: "Light snow",
	73: "Snow",
	75: "Heavy snow",
	77: "Snow",
	80: "Light rain",
	81: "Rain",
	82: "Heavy rain",
	85: "Light snow showers",
	86: "Heavy snow showers",
	95: "Thunderstorm",
	96: "Thunderstorm with hail",
	99: "Thunderstorm with hail",
}

// Service manages location geocoding, forecast fetching, disk caching, and broadcast.
type Service struct {
	srv          *server.Server
	client       *http.Client
	cachePath    string
	lastLocation string
	lastFetch    time.Time
	lastData     WeatherData
	isFetching   bool
	fetchMu      sync.Mutex
	mu           sync.RWMutex
	ticker       *time.Ticker
	quit         chan struct{}
	wg           sync.WaitGroup
}

// New creates and initializes a new Weather Service.
func New(srv *server.Server) *Service {
	home, err := os.UserHomeDir()
	if err != nil {
		home = os.Getenv("HOME")
	}

	cacheDir := filepath.Join(home, ".cache", "matushell")
	_ = os.MkdirAll(cacheDir, 0755)
	cachePath := filepath.Join(cacheDir, "weather.json")

	s := &Service{
		srv:       srv,
		client:    &http.Client{Timeout: defaultTimeout},
		cachePath: cachePath,
		quit:      make(chan struct{}),
	}

	s.loadCache()
	s.registerHandlers()
	s.startPoller()

	return s
}

// Close gracefully stops the background poller.
func (s *Service) Close() {
	if s.ticker != nil {
		s.ticker.Stop()
	}
	close(s.quit)
	s.wg.Wait()
}

func (s *Service) registerHandlers() {
	if s.srv == nil {
		return
	}

	s.srv.RegisterHandler("get_weather", func(client net.Conn, raw []byte) error {
		var req FetchRequest
		hasLocationParam := false
		if len(raw) > 0 {
			_ = json.Unmarshal(raw, &req)
			var rawMap map[string]interface{}
			if err := json.Unmarshal(raw, &rawMap); err == nil {
				_, hasLocationParam = rawMap["location"]
			}
		}

		s.mu.RLock()
		data := s.lastData
		hasData := data.Temperature != "" && data.Temperature != "--"
		loc := s.lastLocation
		lastFetch := s.lastFetch
		s.mu.RUnlock()

		if data.FetchedAt == 0 && !lastFetch.IsZero() {
			data.FetchedAt = lastFetch.Unix()
		}

		_ = s.srv.Reply(client, "weather", data)

		fetchLoc := req.Location
		if !hasLocationParam && loc != "" {
			fetchLoc = loc
		}

		// Auto-fetch if:
		// 1. We don't have data (!hasData)
		// 2. We've never fetched or cache is older than refreshInterval (30m)
		// 3. Requested location changed
		isStale := !hasData || lastFetch.IsZero() || time.Since(lastFetch) >= refreshInterval || (hasLocationParam && req.Location != loc)
		if isStale {
			s.srv.Go(func() {
				if _, err := s.Fetch(fetchLoc, false); err != nil {
					logger.Errorf("Weather", "Auto-fetch error: %v", err)
				}
			})
		}
		return nil
	})

	s.srv.RegisterHandler("fetch_weather", func(client net.Conn, raw []byte) error {
		var req FetchRequest
		if len(raw) > 0 {
			_ = json.Unmarshal(raw, &req)
		}
		s.srv.Go(func() {
			if _, err := s.Fetch(req.Location, req.Force); err != nil {
				logger.Errorf("Weather", "Fetch error: %v", err)
				// Push the last known (or empty) frame so QML clears its loading
				// state instead of hanging until the next poller tick.
				s.mu.RLock()
				data := s.lastData
				s.mu.RUnlock()
				if s.srv != nil {
					s.srv.Broadcast("weather", data)
				}
			}
		})
		return nil
	})
}

func (s *Service) startPoller() {
	s.ticker = time.NewTicker(1 * time.Minute)
	s.wg.Add(1)
	go func() {
		defer s.wg.Done()
		for {
			select {
			case <-s.ticker.C:
				s.mu.RLock()
				loc := s.lastLocation
				lastFetch := s.lastFetch
				s.mu.RUnlock()

				if time.Since(lastFetch) >= refreshInterval {
					if _, err := s.Fetch(loc, true); err != nil {
						logger.Warnf("Weather", "Periodic update error: %v", err)
					}
				}
			case <-s.quit:
				return
			}
		}
	}()
}

// GetIcon returns the Material Symbol icon name for a given WMO code and day/night status.
func GetIcon(code int, isDay bool) string {
	icon, ok := wmoIcons[code]
	if !ok {
		icon = "air"
	}
	if !isDay {
		switch icon {
		case "clear_day":
			icon = "clear_night"
		case "partly_cloudy_day":
			icon = "partly_cloudy_night"
		}
	}
	return icon
}

// GetCondition returns the descriptive text for a given WMO code.
func GetCondition(code int) string {
	if cond, ok := wmoConditions[code]; ok {
		return cond
	}
	return "Unknown"
}

func isoTime(iso string) string {
	if len(iso) >= 16 {
		return iso[11:16]
	}
	return "--"
}

// ResolveLocation turns an input string (city name, "lat,lon", or empty) into lat, lon, and display city name.
func (s *Service) ResolveLocation(ctx context.Context, loc string) (lat, lon float64, cityName string, err error) {
	trimmed := strings.TrimSpace(loc)

	// 1. "lat,lon" coords shortcut
	if commaIdx := strings.IndexByte(trimmed, ','); commaIdx > 0 {
		latStr := strings.TrimSpace(trimmed[:commaIdx])
		lonStr := strings.TrimSpace(trimmed[commaIdx+1:])
		if pLat, errLat := strconv.ParseFloat(latStr, 64); errLat == nil {
			if pLon, errLon := strconv.ParseFloat(lonStr, 64); errLon == nil {
				return pLat, pLon, trimmed, nil
			}
		}
	}

	// 2. City name -> Open-Meteo geocoding
	if len(trimmed) > 0 {
		reqURL := fmt.Sprintf("%s?name=%s&count=1&format=json", geocodingAPI, url.QueryEscape(trimmed))
		req, err := http.NewRequestWithContext(ctx, "GET", reqURL, nil)
		if err != nil {
			return 0, 0, "", err
		}
		req.Header.Set("User-Agent", defaultUserAgent)

		resp, err := s.client.Do(req)
		if err != nil {
			return 0, 0, "", fmt.Errorf("geocoding request failed: %w", err)
		}
		defer func() { _ = resp.Body.Close() }()

		if resp.StatusCode != http.StatusOK {
			return 0, 0, "", fmt.Errorf("geocoding API error (HTTP %d)", resp.StatusCode)
		}

		var geo GeocodingResponse
		if err := json.NewDecoder(resp.Body).Decode(&geo); err != nil {
			return 0, 0, "", fmt.Errorf("geocoding decode error: %w", err)
		}
		if len(geo.Results) == 0 {
			return 0, 0, "", fmt.Errorf("location not found: %s", trimmed)
		}
		res := geo.Results[0]
		return res.Latitude, res.Longitude, res.Name, nil
	}

	// 3. Fallback to IP-API detection (auto-detection when location is empty)
	req, err := http.NewRequestWithContext(ctx, "GET", ipDetectAPI, nil)
	if err != nil {
		return 0, 0, "", err
	}
	req.Header.Set("User-Agent", defaultUserAgent)

	resp, err := s.client.Do(req)
	if err != nil {
		return 0, 0, "", fmt.Errorf("ip auto-detect failed: %w", err)
	}
	defer func() { _ = resp.Body.Close() }()

	var ipRes IPAPIResponse
	if err := json.NewDecoder(resp.Body).Decode(&ipRes); err != nil {
		return 0, 0, "", fmt.Errorf("ip auto-detect decode error: %w", err)
	}

	if ipRes.Status != "success" || ipRes.Lat == 0 && ipRes.Lon == 0 {
		return 0, 0, "", fmt.Errorf("ip auto-detect returned non-success: %s", ipRes.Message)
	}

	return ipRes.Lat, ipRes.Lon, ipRes.City, nil
}

// Fetch requests the latest forecast, caches it to disk, and broadcasts the result.
func (s *Service) Fetch(location string, force bool) (*WeatherData, error) {
	s.mu.RLock()
	cachedData := s.lastData
	hasData := cachedData.Temperature != "" && cachedData.Temperature != "--"
	lastFetch := s.lastFetch
	sameLoc := s.lastLocation == location
	s.mu.RUnlock()

	// If force is false and we already have fresh data for this location, return it.
	if !force && hasData && sameLoc && !lastFetch.IsZero() && time.Since(lastFetch) < refreshInterval {
		return &cachedData, nil
	}

	// Concurrency guard: avoid duplicate simultaneous HTTP fetches.
	s.fetchMu.Lock()
	if s.isFetching {
		s.fetchMu.Unlock()
		return &cachedData, nil
	}
	s.isFetching = true
	s.fetchMu.Unlock()

	defer func() {
		s.fetchMu.Lock()
		s.isFetching = false
		s.fetchMu.Unlock()
	}()

	ctx, cancel := context.WithTimeout(context.Background(), defaultTimeout)
	defer cancel()

	lat, lon, cityName, err := s.ResolveLocation(ctx, location)
	if err != nil {
		return nil, fmt.Errorf("location resolution failed: %w", err)
	}

	forecastURL := fmt.Sprintf("%s?latitude=%.4f&longitude=%.4f&current=temperature_2m,relative_humidity_2m,apparent_temperature,weather_code,wind_speed_10m,is_day,precipitation,cloud_cover,surface_pressure&hourly=temperature_2m,weather_code,precipitation_probability,is_day&forecast_hours=24&daily=weather_code,temperature_2m_max,temperature_2m_min,sunrise,sunset,precipitation_probability_max&forecast_days=7&timezone=auto",
		forecastAPI, lat, lon)

	req, err := http.NewRequestWithContext(ctx, "GET", forecastURL, nil)
	if err != nil {
		return nil, err
	}
	req.Header.Set("User-Agent", defaultUserAgent)

	resp, err := s.client.Do(req)
	if err != nil {
		return nil, fmt.Errorf("open-meteo forecast request failed: %w", err)
	}
	defer func() { _ = resp.Body.Close() }()

	if resp.StatusCode != http.StatusOK {
		return nil, fmt.Errorf("open-meteo returned status: %s", resp.Status)
	}

	var om OpenMeteoResponse
	if err := json.NewDecoder(resp.Body).Decode(&om); err != nil {
		return nil, fmt.Errorf("failed to decode open-meteo response: %w", err)
	}

	isDay := om.Current.IsDay == 1
	icon := GetIcon(om.Current.WeatherCode, isDay)
	cond := GetCondition(om.Current.WeatherCode)

	var sunrise, sunset string
	if len(om.Daily.Sunrise) > 0 {
		sunrise = isoTime(om.Daily.Sunrise[0])
	}
	if len(om.Daily.Sunset) > 0 {
		sunset = isoTime(om.Daily.Sunset[0])
	}

	// Parse hourly forecast (next ~24 hours from current hour)
	var hourly []HourlyItem
	if len(om.Hourly.Time) > 0 {
		nowIso := ""
		if len(om.Current.Time) >= 13 {
			nowIso = om.Current.Time[:13]
		}
		startIdx := 0
		for i, t := range om.Hourly.Time {
			if len(t) >= 13 && t[:13] >= nowIso {
				startIdx = i
				break
			}
		}
		limit := startIdx + 24
		if limit > len(om.Hourly.Time) {
			limit = len(om.Hourly.Time)
		}
		for i := startIdx; i < limit; i++ {
			hCode := 0
			if i < len(om.Hourly.WeatherCode) {
				hCode = om.Hourly.WeatherCode[i]
			}
			hIsDay := true
			if i < len(om.Hourly.IsDay) {
				hIsDay = om.Hourly.IsDay[i] == 1
			}
			hIcon := GetIcon(hCode, hIsDay)
			hTemp := 0.0
			if i < len(om.Hourly.Temperature2m) {
				hTemp = om.Hourly.Temperature2m[i]
			}
			hProb := 0
			if i < len(om.Hourly.PrecipitationProbability) {
				hProb = om.Hourly.PrecipitationProbability[i]
			}
			hourly = append(hourly, HourlyItem{
				Time:        isoTime(om.Hourly.Time[i]),
				Temp:        fmt.Sprintf("%d°", int(math.Round(hTemp))),
				WeatherCode: hCode,
				Icon:        hIcon,
				IsDay:       hIsDay,
				PrecipProb:  fmt.Sprintf("%d%%", hProb),
			})
		}
	}

	// Parse 7-day daily forecast
	var daily []DailyItem
	if len(om.Daily.Time) > 0 {
		for i, dateStr := range om.Daily.Time {
			dCode := 0
			if i < len(om.Daily.WeatherCode) {
				dCode = om.Daily.WeatherCode[i]
			}
			dMax := 0.0
			if i < len(om.Daily.Temperature2mMax) {
				dMax = om.Daily.Temperature2mMax[i]
			}
			dMin := 0.0
			if i < len(om.Daily.Temperature2mMin) {
				dMin = om.Daily.Temperature2mMin[i]
			}
			dProb := 0
			if i < len(om.Daily.PrecipitationProbabilityMax) {
				dProb = om.Daily.PrecipitationProbabilityMax[i]
			}

			label := "Today"
			if i > 0 {
				if t, err := time.Parse("2006-01-02", dateStr); err == nil {
					label = t.Format("Mon")
				}
			}

			daily = append(daily, DailyItem{
				Date:        dateStr,
				Label:       label,
				High:        fmt.Sprintf("%d°", int(math.Round(dMax))),
				Low:         fmt.Sprintf("%d°", int(math.Round(dMin))),
				WeatherCode: dCode,
				Icon:        GetIcon(dCode, true),
				PrecipProb:  fmt.Sprintf("%d%%", dProb),
			})
		}
	}

	now := time.Now()
	data := WeatherData{
		Loading:           false,
		Temperature:       fmt.Sprintf("%d°C", int(math.Round(om.Current.Temperature2m))),
		Location:          cityName,
		Condition:         cond,
		Description:       cond,
		IconName:          icon,
		Humidity:          fmt.Sprintf("%d%%", om.Current.RelativeHumidity2m),
		WindSpeed:         fmt.Sprintf("%d km/h", int(math.Round(om.Current.WindSpeed10m))),
		FeelsLike:         fmt.Sprintf("%d°C", int(math.Round(om.Current.ApparentTemperature))),
		Precipitation:     fmt.Sprintf("%.1f mm", om.Current.Precipitation),
		CloudCover:        fmt.Sprintf("%d%%", int(math.Round(om.Current.CloudCover))),
		Pressure:          fmt.Sprintf("%d hPa", int(math.Round(om.Current.SurfacePressure))),
		Sunrise:           sunrise,
		Sunset:            sunset,
		IsDay:             isDay,
		HourlyForecast:    hourly,
		DailyForecast:     daily,
		FetchedAt:         now.Unix(),
		RequestedLocation: location,
	}

	s.mu.Lock()
	s.lastLocation = location
	s.lastFetch = now
	s.lastData = data
	s.mu.Unlock()

	s.saveCache(data)

	if s.srv != nil {
		s.srv.Broadcast("weather", data)
	}

	logger.Infof("Weather", "Updated forecast for %s: %s, %s", cityName, data.Temperature, data.Condition)
	return &data, nil
}

func (s *Service) loadCache() {
	data, err := os.ReadFile(s.cachePath)
	if err != nil {
		return
	}
	var cached WeatherData
	if err := json.Unmarshal(data, &cached); err == nil && cached.Temperature != "" {
		s.mu.Lock()
		s.lastData = cached
		s.lastLocation = cached.RequestedLocation
		if cached.FetchedAt > 0 {
			s.lastFetch = time.Unix(cached.FetchedAt, 0)
		} else if fi, statErr := os.Stat(s.cachePath); statErr == nil {
			s.lastFetch = fi.ModTime()
		}
		s.mu.Unlock()
	}
}

func (s *Service) saveCache(data WeatherData) {
	bytes, err := json.MarshalIndent(data, "", "  ")
	if err != nil {
		return
	}
	tmp := fmt.Sprintf("%s.tmp.%d", s.cachePath, os.Getpid())
	if err := os.WriteFile(tmp, bytes, 0644); err == nil {
		_ = os.Rename(tmp, s.cachePath)
	}
}
