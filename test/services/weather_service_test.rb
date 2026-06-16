require "test_helper"

class WeatherServiceTest < ActiveSupport::TestCase
  # Mock class for HTTP responses
  class MockHttpResponse
    attr_reader :code, :body, :message

    def initialize(code, body, message = "OK")
      @code = code
      @body = body
      @message = message
    end

    def is_a?(klass)
      if klass == Net::HTTPSuccess
        @code.to_i >= 200 && @code.to_i < 300
      else
        super
      end
    end
  end

  setup do
    # Swap out the null cache store with memory store for this test suite
    @original_cache = Rails.cache
    Rails.cache = ActiveSupport::Cache.lookup_store(:memory_store)
    Rails.cache.clear
    
    # Define Net::HTTP mock interface safely (once)
    unless Net::HTTP.respond_to?(:mock_geocoding_response=)
      class << Net::HTTP
        attr_accessor :mock_geocoding_response, :mock_weather_response
        alias_method :original_get_response_for_test, :get_response rescue nil
        
        def get_response(uri)
          if uri.host.include?("geocoding-api")
            @mock_geocoding_response || raise("Mock geocoding response not configured")
          else
            @mock_weather_response || raise("Mock weather response not configured")
          end
        end
      end
    end

    # Sample mock weather data from Open-Meteo
    @mock_weather_response_json = {
      "latitude" => 37.7749,
      "longitude" => -122.4194,
      "current" => {
        "time" => "2026-06-16T12:00",
        "temperature_2m" => 72.4,
        "apparent_temperature" => 71.0,
        "precipitation" => 0.0,
        "weather_code" => 0,
        "wind_speed_10m" => 8.5,
        "relative_humidity_2m" => 55
      },
      "daily" => {
        "time" => ["2026-06-16", "2026-06-17", "2026-06-18", "2026-06-19", "2026-06-20", "2026-06-21", "2026-06-22"],
        "weather_code" => [0, 1, 2, 3, 45, 61, 95],
        "temperature_2m_max" => [75.0, 74.0, 72.0, 70.0, 68.0, 65.0, 64.0],
        "temperature_2m_min" => [55.0, 54.0, 53.0, 52.0, 50.0, 48.0, 47.0],
        "precipitation_probability_max" => [0, 5, 10, 20, 40, 80, 95]
      }
    }.to_json
  end

  teardown do
    # Clear mock states between tests
    Net::HTTP.mock_geocoding_response = nil
    Net::HTTP.mock_weather_response = nil
    
    # Restore original cache store
    Rails.cache = @original_cache
  end

  test "raises error when address is blank" do
    service = WeatherService.new("")
    assert_raises(WeatherService::GeocodingError) do
      service.fetch_forecast
    end
  end

  test "raises error when address cannot be resolved by geocoder" do
    service = WeatherService.new("Invalid Address Location That Does Not Exist")
    Net::HTTP.mock_geocoding_response = MockHttpResponse.new("200", { "results" => [] }.to_json)
    
    assert_raises(WeatherService::GeocodingError) do
      service.fetch_forecast
    end
  end

  test "successfully geocodes, fetches weather data, and caches by zip code" do
    service = WeatherService.new("90210")
    
    geocoding_json = {
      "results" => [
        {
          "latitude" => 34.0901,
          "longitude" => -118.4065,
          "name" => "Beverly Hills",
          "admin1" => "California",
          "country" => "United States",
          "postcodes" => ["90209", "90210", "90211"]
        }
      ]
    }.to_json

    Net::HTTP.mock_geocoding_response = MockHttpResponse.new("200", geocoding_json)
    Net::HTTP.mock_weather_response = MockHttpResponse.new("200", @mock_weather_response_json)

    # 1st Request: Cache Miss
    result = service.fetch_forecast
    
    assert_equal "Beverly Hills, California, United States", result[:resolved_address]
    assert_equal "90210", result[:zip_code]
    assert_equal 34.0901, result[:latitude]
    assert_equal -118.4065, result[:longitude]
    refute result[:from_cache], "First call should fetch live, not from cache"
    assert_equal 72, result[:forecast][:current][:temp]
    assert_equal 71, result[:forecast][:current][:apparent_temp]
    assert_equal 6, result[:forecast][:extended].size
    
    # 2nd Request: Cache Hit
    service2 = WeatherService.new("90210")
    result2 = service2.fetch_forecast
    
    assert result2[:from_cache], "Second call for the same zip code should be cached"
    assert_equal 72, result2[:forecast][:current][:temp]
  end

  test "falls back to caching by rounded coordinates when zip code is missing" do
    service = WeatherService.new("Coords Only")
    
    geocoding_json = {
      "results" => [
        {
          "latitude" => 48.8584,
          "longitude" => 2.2945,
          "name" => "Eiffel Tower",
          "admin1" => "Île-de-France",
          "country" => "France"
        }
      ]
    }.to_json

    Net::HTTP.mock_geocoding_response = MockHttpResponse.new("200", geocoding_json)
    Net::HTTP.mock_weather_response = MockHttpResponse.new("200", @mock_weather_response_json)

    # 1st Request: Cache Miss
    result = service.fetch_forecast
    assert_nil result[:zip_code]
    refute result[:from_cache]

    # 2nd Request: Cache Hit via coordinates key
    service2 = WeatherService.new("Coords Only")
    result2 = service2.fetch_forecast
    assert result2[:from_cache], "Fallback coordinate cache lookup should trigger cache hit"
  end

  test "raises error when Weather API responds with an error status" do
    service = WeatherService.new("90210")
    
    geocoding_json = {
      "results" => [
        {
          "latitude" => 34.0901,
          "longitude" => -118.4065,
          "name" => "Beverly Hills",
          "admin1" => "California",
          "country" => "United States",
          "postcodes" => ["90210"]
        }
      ]
    }.to_json

    Net::HTTP.mock_geocoding_response = MockHttpResponse.new("200", geocoding_json)
    Net::HTTP.mock_weather_response = MockHttpResponse.new("500", "Internal Server Error", "Internal Server Error")

    assert_raises(WeatherService::ApiError) do
      service.fetch_forecast
    end
  end
end
