package weather

// GeocodingResponse represents response from Open-Meteo geocoding API.
type GeocodingResponse struct {
	Results []struct {
		Name      string  `json:"name"`
		Latitude  float64 `json:"latitude"`
		Longitude float64 `json:"longitude"`
		Country   string  `json:"country"`
	} `json:"results"`
}

// IPAPIResponse represents response from ip-api.com.
type IPAPIResponse struct {
	Status  string  `json:"status"`
	Message string  `json:"message"`
	City    string  `json:"city"`
	Lat     float64 `json:"lat"`
	Lon     float64 `json:"lon"`
}

// OpenMeteoResponse represents full forecast response from Open-Meteo.
type OpenMeteoResponse struct {
	Current struct {
		Time                string  `json:"time"`
		Temperature2m       float64 `json:"temperature_2m"`
		RelativeHumidity2m  int     `json:"relative_humidity_2m"`
		ApparentTemperature float64 `json:"apparent_temperature"`
		WeatherCode         int     `json:"weather_code"`
		WindSpeed10m        float64 `json:"wind_speed_10m"`
		IsDay               int     `json:"is_day"`
		Precipitation       float64 `json:"precipitation"`
		CloudCover          float64 `json:"cloud_cover"`
		SurfacePressure     float64 `json:"surface_pressure"`
	} `json:"current"`
	Hourly struct {
		Time                     []string  `json:"time"`
		Temperature2m            []float64 `json:"temperature_2m"`
		WeatherCode              []int     `json:"weather_code"`
		PrecipitationProbability []int     `json:"precipitation_probability"`
		IsDay                    []int     `json:"is_day"`
	} `json:"hourly"`
	Daily struct {
		Time                        []string  `json:"time"`
		WeatherCode                 []int     `json:"weather_code"`
		Temperature2mMax            []float64 `json:"temperature_2m_max"`
		Temperature2mMin            []float64 `json:"temperature_2m_min"`
		Sunrise                     []string  `json:"sunrise"`
		Sunset                      []string  `json:"sunset"`
		PrecipitationProbabilityMax []int     `json:"precipitation_probability_max"`
	} `json:"daily"`
}

// HourlyItem represents a single hour forecast.
type HourlyItem struct {
	Time        string `json:"time"`
	Temp        string `json:"temp"`
	WeatherCode int    `json:"weatherCode"`
	Icon        string `json:"icon"`
	IsDay       bool   `json:"isDay"`
	PrecipProb  string `json:"precipProb"`
}

// DailyItem represents a single day forecast.
type DailyItem struct {
	Date        string `json:"date"`
	Label       string `json:"label"`
	High        string `json:"high"`
	Low         string `json:"low"`
	WeatherCode int    `json:"weatherCode"`
	Icon        string `json:"icon"`
	PrecipProb  string `json:"precipProb"`
}

// WeatherData represents downstream weather payload delivered over socket.
type WeatherData struct {
	Loading           bool         `json:"loading"`
	Temperature       string       `json:"temperature"`
	Location          string       `json:"location"`
	Condition         string       `json:"condition"`
	Description       string       `json:"description"`
	IconName          string       `json:"iconName"`
	Humidity          string       `json:"humidity"`
	WindSpeed         string       `json:"windSpeed"`
	FeelsLike         string       `json:"feelsLike"`
	Precipitation     string       `json:"precipitation"`
	CloudCover        string       `json:"cloudCover"`
	Pressure          string       `json:"pressure"`
	Sunrise           string       `json:"sunrise"`
	Sunset            string       `json:"sunset"`
	IsDay             bool         `json:"isDay"`
	HourlyForecast    []HourlyItem `json:"hourlyForecast"`
	DailyForecast     []DailyItem  `json:"dailyForecast"`
	FetchedAt         int64        `json:"fetchedAt,omitempty"`
	RequestedLocation string       `json:"requestedLocation,omitempty"`
}

// FetchRequest represents incoming request from socket client.
type FetchRequest struct {
	Location string `json:"location"`
	Force    bool   `json:"force"`
}
