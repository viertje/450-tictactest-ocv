package ch.bbw.m450.tictactoe.environment;

import static org.assertj.core.api.Assertions.assertThat;
import static org.junit.jupiter.api.Assumptions.assumeTrue;

import java.io.IOException;
import java.net.InetSocketAddress;
import java.net.Socket;
import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.time.Duration;
import java.util.Optional;
import java.util.UUID;
import java.util.concurrent.TimeUnit;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Tag;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.Timeout;

/**
 * Environment tests: is a DEPLOYED environment configured the way the environment matrix
 * (docs/environments.md, section 2.1) demands? Whether it runs and reports the right version is
 * the job of the smoke tests in the pipeline; these tests do not repeat that.
 * <p>
 * Rules for every test in this class:
 * <ul>
 *   <li>Read-only: only GET requests and one TCP connect, nothing in the environment changes.</li>
 *   <li>Timeout: an unreachable environment fails the test, it never hangs the build.</li>
 *   <li>Tied to a test goal ({@code TZ-Uxx}) in the display name, so the report shows which
 *	   requirement is violated.</li>
 *   <li>Tests that only apply to one environment are <em>skipped</em> in the other (JUnit
 *	   assumptions), so they are never counted as passed there.</li>
 * </ul>
 * The target comes from the call, see {@link TargetEnvironment}. Run with
 * {@code .\scripts\run-environment-tests.ps1 -Environment prod}.
 */
@Tag("environment")
@Timeout(value = 30, unit = TimeUnit.SECONDS)
class EnvironmentTest {

	private static final int CONNECT_TIMEOUT_MILLIS = 5_000;
	private static final Duration REQUEST_TIMEOUT = Duration.ofSeconds(8);

	private static final Pattern CONSOLE_URL = setting("consoleUrl");
	private static final Pattern VERSION_URL = setting("versionUrl");
	private static final Pattern ENVIRONMENT = setting("environment");

	/**
	 * What a player must never see on prod: stack traces, source locations, server paths, a
	 * leftover local address or debug output (environment matrix, row "Debug-Ausgaben").
	 */
	private static final Pattern INTERNAL_DETAILS = Pattern.compile(
			"Exception|Traceback|stack ?trace|\\.java:\\d+|/opt/tictactest|localhost|DEBUG",
			Pattern.CASE_INSENSITIVE);

	private static TargetEnvironment target;
	private static HttpClient http;

	@BeforeAll
	static void readTarget() {
		target = TargetEnvironment.fromConfiguration();
		http = HttpClient.newBuilder()
				.connectTimeout(Duration.ofMillis(CONNECT_TIMEOUT_MILLIS))
				.followRedirects(HttpClient.Redirect.NEVER)
				.build();
		System.out.println("Environment tests against " + target.name() + " (" + target.frontendUrl() + ")");
	}

	// ------------------------------------------------------------------
	// both environments
	// ------------------------------------------------------------------

	@Test
	@DisplayName("TZ-U02: the frontend uses the web console and version endpoint of its own environment")
	void frontendUsesTheBackendOfTheSameEnvironment() throws Exception {
		String config = body(target.frontend("/config.js"));

		assertThat(valueOf(CONSOLE_URL, config))
				.as("consoleUrl in config.js of %s", target.name())
				.isEqualTo(withoutTrailingSlash(target.consoleUrl()));
		assertThat(valueOf(VERSION_URL, config))
				.as("versionUrl in config.js of %s", target.name())
				.isEqualTo(withoutTrailingSlash(target.versionUrl()));
	}

	// ------------------------------------------------------------------
	// staging only
	// ------------------------------------------------------------------

	@Test
	@DisplayName("TZ-U03: staging shows the STAGING notice")
	void stagingAnnouncesItself() throws Exception {
		assumeTrue(target.isStaging(), "only applies to staging");

		assertThat(valueOf(ENVIRONMENT, body(target.frontend("/config.js"))))
				.as("environment in config.js").isEqualTo("staging");
		assertThat(body(target.frontend("/index.html")))
				.as("the page must contain the banner element that app.js fills")
				.contains("id=\"environment-banner\"");
	}

	// ------------------------------------------------------------------
	// prod only
	// ------------------------------------------------------------------

	@Test
	@DisplayName("TZ-U01: port 22 is not reachable from outside on prod")
	void sshPortIsClosedOnProd() {
		assumeTrue(target.isProd(), "only applies to prod (on staging SSH may be opened for one's own IP)");
		String host = target.consoleUrl().getHost();
		int versionPort = portOf(target.versionUrl());

		// Without this check a dead server would pass: "closed" must not mean "nobody home".
		assertThat(canConnect(host, versionPort))
				.as("%s must answer on port %d, otherwise a closed port 22 proves nothing", host, versionPort)
				.isTrue();
		assertThat(canConnect(host, target.sshPort()))
				.as("port %d on %s must not be reachable from outside", target.sshPort(), host)
				.isFalse();
	}

	@Test
	@DisplayName("TZ-U04: no staging notice is visible on prod")
	void noStagingNoticeOnProd() throws Exception {
		assumeTrue(target.isProd(), "only applies to prod");
		String config = body(target.frontend("/config.js"));

		assertThat(valueOf(ENVIRONMENT, config)).as("environment in config.js").isEqualTo("prod");
		assertThat(config).as("config.js of prod").doesNotContainIgnoringCase("staging");
		assertThat(body(target.frontend("/index.html"))).as("index.html of prod").doesNotContainIgnoringCase("staging");
	}

	@Test
	@DisplayName("TZ-U05: no debug output or internal details on prod")
	void noInternalDetailsOnProd() throws Exception {
		assumeTrue(target.isProd(), "only applies to prod");
		String missing = "/no-such-page-" + UUID.randomUUID();

		// The configuration, plus the error pages of both web servers: errors are where
		// stack traces and paths leak first.
		for (URI address : new URI[] {
				target.frontend("/config.js"),
				target.frontend(missing),
				target.backend(missing),
				target.backend("/debug") }) {
			assertThat(firstInternalDetail(body(address)))
					.as("internal detail in the response of %s", address)
					.isEmpty();
		}
	}

	// ------------------------------------------------------------------
	// helpers
	// ------------------------------------------------------------------

	/** Body of a GET request; the status is deliberately not judged (error pages are checked too). */
	private static String body(URI address) throws IOException, InterruptedException {
		HttpRequest request = HttpRequest.newBuilder(address).timeout(REQUEST_TIMEOUT).GET().build();
		return http.send(request, HttpResponse.BodyHandlers.ofString()).body();
	}

	/** True if something accepts a TCP connection; false if refused, filtered or timed out. */
	private static boolean canConnect(String host, int port) {
		try (Socket socket = new Socket()) {
			socket.connect(new InetSocketAddress(host, port), CONNECT_TIMEOUT_MILLIS);
			return true;
		} catch (IOException e) {
			return false;
		}
	}

	private static int portOf(URI address) {
		return address.getPort() != -1 ? address.getPort() : "https".equals(address.getScheme()) ? 443 : 80;
	}

	private static Optional<String> firstInternalDetail(String text) {
		Matcher matcher = INTERNAL_DETAILS.matcher(text);
		return matcher.find() ? Optional.of(matcher.group()) : Optional.empty();
	}

	private static Pattern setting(String key) {
		return Pattern.compile(key + "\\s*:\\s*\"([^\"]*)\"");
	}

	/** The value of a setting in config.js, or "" if the setting is missing. */
	private static String valueOf(Pattern setting, String config) {
		Matcher matcher = setting.matcher(config);
		return matcher.find() ? matcher.group(1) : "";
	}

	private static String withoutTrailingSlash(URI address) {
		String text = address.toString();
		return text.endsWith("/") ? text.substring(0, text.length() - 1) : text;
	}
}
