Geocoder.configure(
  # Geocoding service timeout (default 3s)
  timeout: 5,

  # IP address geocoding service (default :ipinfo_io)
  # ip_lookup: :ipinfo_io,

  # Base street address geocoding service (default :nominatim)
  lookup: :nominatim,

  # Use HTTPS instead of HTTP
  use_https: true,

  # HTTP headers for geocoding service (required by Nominatim to avoid blocking)
  http_headers: {
    "User-Agent" => "RailsWeatherAppAssignment/1.0 (engineering-assignment@example.com)"
  }
)
