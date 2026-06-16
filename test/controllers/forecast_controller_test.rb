require "test_helper"

class ForecastControllerTest < ActionDispatch::IntegrationTest
  # Custom mock service object
  class MockWeatherService
    def initialize(result_or_exception)
      @result_or_exception = result_or_exception
    end

    def fetch_forecast
      if @result_or_exception.is_a?(StandardError)
        raise @result_or_exception
      else
        @result_or_exception
      end
    end
  end

  setup do
    # Clear cookies
    cookies.delete(:recent_searches)

    # Inject mock capability into WeatherService class safely (once)
    unless WeatherService.respond_to?(:mock_service=)
      class << WeatherService
        attr_accessor :mock_service
        alias_method :original_new_for_test, :new rescue nil
        
        def new(address)
          @mock_service || original_new_for_test(address)
        end
      end
    end

    @mock_forecast_result = {
      resolved_address: "1600 Amphitheatre Pkwy, Mountain View, CA 94043, USA",
      zip_code: "94043",
      latitude: 37.422,
      longitude: -122.084,
      from_cache: false,
      forecast: {
        current: {
          temp: 72,
          apparent_temp: 70,
          weather_code: 1,
          wind_speed: 6.5,
          humidity: 62,
          precipitation: 0.0
        },
        today: {
          date: Date.current,
          weather_code: 1,
          temp_max: 78,
          temp_min: 58,
          precipitation_probability: 10
        },
        extended: [
          { date: Date.tomorrow, weather_code: 3, temp_max: 70, temp_min: 55, precipitation_probability: 20 },
          { date: Date.tomorrow + 1.day, weather_code: 61, temp_max: 68, temp_min: 54, precipitation_probability: 60 }
        ]
      }
    }
  end

  teardown do
    WeatherService.mock_service = nil
  end

  test "should get index with search input" do
    get root_url
    assert_response :success
    assert_select "input[placeholder*='Street address']"
    assert_select "h1", text: "Skyline Forecast"
    assert_nil css_select(".resolved-address").first
  end

  test "should retrieve weather and show dashboard on valid search" do
    mock_instance = MockWeatherService.new(@mock_forecast_result)
    WeatherService.mock_service = mock_instance

    get root_url, params: { address: "Mountain View, CA" }
    
    assert_response :success
    assert_select "h2.resolved-address", text: "1600 Amphitheatre Pkwy, Mountain View, CA 94043, USA"
    assert_select ".current-temp", text: "72°F"
    assert_select ".cache-badge", text: /Live Fetch/
    
    # Verify recent searches are rendered
    assert_select ".history-chip", text: /1600 Amphitheatre Pkwy/
    
    # Verify cookie was set
    cookie_val = cookies[:recent_searches]
    refute_nil cookie_val
    searches = JSON.parse(cookie_val)
    assert_equal 1, searches.size
    assert_equal "1600 Amphitheatre Pkwy, Mountain View, CA 94043, USA", searches.first["address"]
    assert_equal "94043", searches.first["zip_code"]
  end

  test "should render flash alert when GeocodingError is raised" do
    mock_instance = MockWeatherService.new(WeatherService::GeocodingError.new("Could not resolve the address: 'Unknown Place'"))
    WeatherService.mock_service = mock_instance

    get root_url, params: { address: "Unknown Place" }
    
    assert_response :success
    assert_select ".alert-message", text: "Could not resolve the address: 'Unknown Place'"
    assert_nil css_select(".resolved-address").first
  end

  test "should render flash alert when ApiError is raised" do
    mock_instance = MockWeatherService.new(WeatherService::ApiError.new("Failed to retrieve weather details from the provider"))
    WeatherService.mock_service = mock_instance

    get root_url, params: { address: "San Francisco" }
    
    assert_response :success
    assert_select ".alert-message", text: "Failed to retrieve weather details from the provider"
    assert_nil css_select(".resolved-address").first
  end
end
