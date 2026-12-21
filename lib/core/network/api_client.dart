abstract class ApiClient {
  Future<void> post(String route, Map<String, Object> body);
}
