package ch.bbw.m450.tictactoe.environment;

import java.net.URI;
import java.util.List;
import java.util.Locale;

/**
 * The environment the environment tests run against. Nothing is hard-wired: every value is
 * passed in when the tests are started, either as an environment variable (the names are those
 * of the GitHub Environment variables, so the pipeline can pass them straight through) or as a
 * system property {@code -Dtictactest.<NAME>=...}, which wins if both are set.
 *
 * <ul>
 *   <li>{@code TARGET_ENVIRONMENT}: {@code staging} or {@code prod}</li>
 *   <li>{@code FRONTEND_URL}: where the game page is served</li>
 *   <li>{@code VERSION_URL}: the version endpoint of the backend</li>
 *   <li>{@code CONSOLE_URL}: the web console the frontend must use</li>
 *   <li>{@code SSH_PORT}: optional, defaults to 22 (only changed to test against a local copy)</li>
 * </ul>
 * A missing or unknown value throws: a misconfigured run must fail, never pass by testing nothing.
 */
record TargetEnvironment(String name, URI frontendUrl, URI versionUrl, URI consoleUrl, int sshPort) {

	private static final List<String> KNOWN = List.of("staging", "prod");

	static TargetEnvironment fromConfiguration() {
		String name = required("TARGET_ENVIRONMENT").toLowerCase(Locale.ROOT);
		if (!KNOWN.contains(name)) {
			throw new IllegalStateException("TARGET_ENVIRONMENT must be one of " + KNOWN + ", got '" + name + "'");
		}
		return new TargetEnvironment(name, uri("FRONTEND_URL"), uri("VERSION_URL"), uri("CONSOLE_URL"),
				Integer.parseInt(lookup("SSH_PORT").orElse("22")));
	}

	boolean isProd() {
		return name.equals("prod");
	}

	boolean isStaging() {
		return name.equals("staging");
	}

	/** An address on the frontend, e.g. {@code frontend("/config.js")}. */
	URI frontend(String path) {
		return resolve(frontendUrl, path);
	}

	/** An address on the backend's web server (the version endpoint), e.g. {@code backend("/debug")}. */
	URI backend(String path) {
		return resolve(versionUrl, path);
	}

	private static URI resolve(URI base, String path) {
		String root = base.getScheme() + "://" + base.getAuthority();
		return URI.create(root + path);
	}

	private static java.util.Optional<String> lookup(String key) {
		String value = System.getProperty("tictactest." + key);
		if (value == null || value.isBlank()) {
			value = System.getenv(key);
		}
		return java.util.Optional.ofNullable(value).map(String::trim).filter(v -> !v.isEmpty());
	}

	private static String required(String key) {
		return lookup(key).orElseThrow(() -> new IllegalStateException(
				key + " is not set. Pass it as environment variable or as -Dtictactest." + key
						+ "=... (see scripts/run-environment-tests.ps1)"));
	}

	private static URI uri(String key) {
		URI uri = URI.create(required(key));
		if (uri.getHost() == null) {
			throw new IllegalStateException(key + " is not an absolute URL: " + uri);
		}
		return uri;
	}
}
