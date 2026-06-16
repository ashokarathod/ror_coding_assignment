module ForecastHelper
  WEATHER_CODES = {
    0 => { label: "Clear Sky", icon: "sun", theme: "weather-sunny" },
    1 => { label: "Mainly Clear", icon: "cloud-sun", theme: "weather-sunny" },
    2 => { label: "Partly Cloudy", icon: "cloud-sun", theme: "weather-cloudy" },
    3 => { label: "Overcast", icon: "cloud", theme: "weather-cloudy" },
    45 => { label: "Foggy", icon: "cloud-fog", theme: "weather-foggy" },
    48 => { label: "Depositing Rime Fog", icon: "cloud-fog", theme: "weather-foggy" },
    51 => { label: "Light Drizzle", icon: "cloud-drizzle", theme: "weather-rainy" },
    53 => { label: "Moderate Drizzle", icon: "cloud-drizzle", theme: "weather-rainy" },
    55 => { label: "Dense Drizzle", icon: "cloud-drizzle", theme: "weather-rainy" },
    56 => { label: "Light Freezing Drizzle", icon: "cloud-drizzle", theme: "weather-snowy" },
    57 => { label: "Dense Freezing Drizzle", icon: "cloud-drizzle", theme: "weather-snowy" },
    61 => { label: "Slight Rain", icon: "cloud-rain", theme: "weather-rainy" },
    63 => { label: "Moderate Rain", icon: "cloud-rain", theme: "weather-rainy" },
    65 => { label: "Heavy Rain", icon: "cloud-rain", theme: "weather-rainy" },
    66 => { label: "Light Freezing Rain", icon: "cloud-rain", theme: "weather-snowy" },
    67 => { label: "Heavy Freezing Rain", icon: "cloud-rain", theme: "weather-snowy" },
    71 => { label: "Slight Snowfall", icon: "snowflake", theme: "weather-snowy" },
    73 => { label: "Moderate Snowfall", icon: "snowflake", theme: "weather-snowy" },
    75 => { label: "Heavy Snowfall", icon: "snowflake", theme: "weather-snowy" },
    77 => { label: "Snow Grains", icon: "snowflake", theme: "weather-snowy" },
    80 => { label: "Slight Rain Showers", icon: "cloud-rain-wind", theme: "weather-rainy" },
    81 => { label: "Moderate Rain Showers", icon: "cloud-rain-wind", theme: "weather-rainy" },
    82 => { label: "Violent Rain Showers", icon: "cloud-rain-wind", theme: "weather-rainy" },
    85 => { label: "Slight Snow Showers", icon: "snowflake", theme: "weather-snowy" },
    86 => { label: "Heavy Snow Showers", icon: "snowflake", theme: "weather-snowy" },
    95 => { label: "Thunderstorm", icon: "cloud-lightning", theme: "weather-stormy" },
    96 => { label: "Thunderstorm with Slight Hail", icon: "cloud-lightning", theme: "weather-stormy" },
    99 => { label: "Thunderstorm with Heavy Hail", icon: "cloud-lightning", theme: "weather-stormy" }
  }.freeze

  def weather_condition_name(code)
    WEATHER_CODES.fetch(code, { label: "Unknown" })[:label]
  end

  def weather_condition_icon(code)
    WEATHER_CODES.fetch(code, { icon: "help-circle" })[:icon]
  end

  def weather_theme_class(code)
    WEATHER_CODES.fetch(code, { theme: "weather-default" })[:theme]
  end
end
