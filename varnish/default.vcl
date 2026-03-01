vcl 4.1;

backend default {
    .host = "nginx";
    .port = "8080";
    .first_byte_timeout = 300s;
    .between_bytes_timeout = 300s;
    .probe = {
        .url = "/healthz";
        .timeout = 5s;
        .interval = 10s;
        .window = 5;
        .threshold = 3;
    };
}

acl purge {
    "localhost";
    "127.0.0.1";
    "::1";
    "frontend";  # docker network alias
}

sub vcl_recv {
    # Normalize
    set req.http.X-Forwarded-Proto = if (req.http.X-Forwarded-Proto, req.http.X-Forwarded-Proto, "http");
    set req.http.X-Forwarded-For = client.ip;

    # Bypass for admin and APIs requiring freshness
    if (req.url ~ "^/(rest|graphql|admin|checkout|customer|cart|account)") {
        return (pass);
    }

    # Only cache GET/HEAD
    if (req.method != "GET" && req.method != "HEAD") {
        return (pass);
    }

    # Strip cookies for static files
    if (req.url ~ "\.(png|gif|jpg|jpeg|svg|ico|css|js|woff2|woff|ttf|otf|eot)(\?.*)?$") {
        unset req.http.cookie;
    }

    # Magento purge support
    if (req.method == "PURGE") {
        if (!client.ip ~ purge) {
            return (synth(405, "Not allowed"));
        }
        return (purge);
    }
}

sub vcl_backend_response {
    # Do not cache error responses
    if (beresp.status >= 500) {
        set beresp.ttl = 0s;
        set beresp.uncacheable = true;
        return (deliver);
    }

    # Static assets long TTL
    if (bereq.url ~ "\.(png|gif|jpg|jpeg|svg|ico|css|js|woff2|woff|ttf|otf|eot)(\?.*)?$") {
        set beresp.ttl = 24h;
        set beresp.http.Cache-Control = "public, max-age=86400";
    }
}

sub vcl_deliver {
    # Add debugging headers (can be removed in prod)
    set resp.http.X-Cache = resp.was_304 ? "HIT" : "MISS";
}
