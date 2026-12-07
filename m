From: Kamil Rodzik <kamil.rodzik@intive.com>
Date: Mon, 07 Dec 2026 15:43:00 +0100
Subject: [PATCH 2/2] gweb: Use TLS again for https URLs
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261207-gweb-send-watch-and-tls-v1-2-f798f1aca975@intive.com>
References: <20261207-gweb-send-watch-and-tls-v1-0-f798f1aca975@intive.com>
In-Reply-To: <20261207-gweb-send-watch-and-tls-v1-0-f798f1aca975@intive.com>
To: connman@lists.linux.dev
Cc: Grant Erickson <gerickson@nuovations.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796654578; l=1129;
 i=kamil.rodzik@intive.com; s=20261207; h=from:subject:message-id;
 bh=bbB9OaPs5BjhbSFm+mHmfGHfpcH0UyR+mH7nMmTONLE=;
 b=ZGYx0Soxg6VOznEtZfaxhWgmBLHxGC+lX/qDMOwYX+1s0OC7Oe7qw9vkAXFzQAuhrrBbm+omp
 icSC9InO8QzCl9g8+rVqbO+OvmCI1IBxK0bRVc0FG+CfLopUK5nozB5
X-Developer-Key: i=kamil.rodzik@intive.com; a=ed25519;
 pk=o4bFrhquWwCsoR55zwQg1j4VYWHF+kKqaKFitEdzWOU=
X-Endpoint-Received: by B4 Relay for kamil.rodzik@intive.com/20261207 with auth_id=1781
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Since the URL parsing was refactored, a request for an https URL gets
port 443 but no longer sets SESSION_FLAG_USE_TLS. gweb then opens a
plain TCP connection to port 443 and sends the request unencrypted,
and the server rejects it. This breaks every https request, including
online check redirects to https portals.

Set the flag again for the https scheme.

Fixes: 35b9bec4248f ("gweb: Refactor 'parse_request_and_proxy_urls'.")
---
 gweb/gweb.c | 5 +++--
 1 file changed, 3 insertions(+), 2 deletions(-)

diff --git a/gweb/gweb.c b/gweb/gweb.c
index b63f6a67..21bcc089 100644
--- a/gweb/gweb.c
+++ b/gweb/gweb.c
@@ -2298,9 +2298,10 @@ static int parse_request_url(struct web_session *session,
 	 * the "http" scheme and port 80.
 	 */
 	if (scheme) {
-		if (g_ascii_strcasecmp(scheme, "https") == 0)
+		if (g_ascii_strcasecmp(scheme, "https") == 0) {
 			session->port = 443;
-		else if (g_ascii_strcasecmp(scheme, "http") == 0)
+			session->flags |= SESSION_FLAG_USE_TLS;
+		} else if (g_ascii_strcasecmp(scheme, "http") == 0)
 			session->port = 80;
 		else {
 			err = -EINVAL;

-- 
2.34.1

