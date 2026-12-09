From: =?utf-8?q?Beno=C3=AEt_Perrin?= <benoit.perrin@m4x.org>
Date: Wed, 09 Dec 2026 13:09:24 +0100
Subject: [PATCH BlueZ 1/2] audio: Fix service stuck connecting when stream
 is released
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261209-a2dp-open-collision-v1-1-20d53f68519e@m4x.org>
References: <20261209-a2dp-open-collision-v1-0-20d53f68519e@m4x.org>
In-Reply-To: <20261209-a2dp-open-collision-v1-0-20d53f68519e@m4x.org>
To: Linux Bluetooth <linux-bluetooth@vger.kernel.org>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796818355; l=2217;
 i=benoit.perrin@m4x.org; s=20261209; h=from:subject:message-id;
 bh=hWSl3FeUeEPTBCs6CnYuaGyKiJAca9nzOX55K4+QiGk=;
 b=HgoCgYNgp0hzeXqCukD5aAdSiZq4hyfwQde2JoNxIeclkATe10OF2Pk84QL8NIf6sTFxFoaDy
 dNE6H84CiV+DCxFB08gQsLy1RmGONRsgiAaK2Ny59SbwjvwL2GIog/x
X-Developer-Key: i=benoit.perrin@m4x.org; a=ed25519;
 pk=HULaTzCz1QTCbYwWJQ2w9pdGDSb2y5p16zHkLPREngU=
X-Endpoint-Received: by B4 Relay for benoit.perrin@m4x.org/20261209 with auth_id=1811
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

If the stream of a connecting service goes back to idle after its
setup callback has been called with it, e.g. when the remote Open
collides with ours and the transport channel is then never connected,
nothing completes the service: Device1.Connect() gets no reply until
the link is lost, and then fails with br-connection-busy until
Device1.Disconnect() is called.

Complete the service with -EAGAIN when the stream goes idle, which
only has effect while it is still connecting, so the policy plugin
can retry the connection.

Link: https://github.com/bluez/bluez/issues/2989
Fixes: 745a7e2b0cf9 ("audio/sink: Fix not notifying service about connection state")
Fixes: 5e8b5ce9fcca ("audio/source: Fix not notifying service about connection state")
Assisted-by: Claude:claude-fable-5-2
---
 profiles/audio/sink.c   | 7 +++++++
 profiles/audio/source.c | 7 +++++++
 2 files changed, 14 insertions(+)

diff --git a/profiles/audio/sink.c b/profiles/audio/sink.c
index 3363f421f..95c710552 100644
--- a/profiles/audio/sink.c
+++ b/profiles/audio/sink.c
@@ -152,6 +152,13 @@ static void stream_state_changed(struct avdtp_stream *stream,
 		}
 		sink->stream = NULL;
 		sink->cb_id = 0;
+
+		/*
+		 * The stream may be released before reaching OPEN, e.g.
+		 * if its transport channel is never connected, in which
+		 * case nothing else completes the connection.
+		 */
+		btd_service_connecting_complete(sink->service, -EAGAIN);
 		break;
 	case AVDTP_STATE_OPEN:
 		btd_service_connecting_complete(sink->service, 0);
diff --git a/profiles/audio/source.c b/profiles/audio/source.c
index 54f9c4a4e..10c16920e 100644
--- a/profiles/audio/source.c
+++ b/profiles/audio/source.c
@@ -149,6 +149,13 @@ static void stream_state_changed(struct avdtp_stream *stream,
 		}
 		source->stream = NULL;
 		source->cb_id = 0;
+
+		/*
+		 * The stream may be released before reaching OPEN, e.g.
+		 * if its transport channel is never connected, in which
+		 * case nothing else completes the connection.
+		 */
+		btd_service_connecting_complete(source->service, -EAGAIN);
 		break;
 	case AVDTP_STATE_OPEN:
 		btd_service_connecting_complete(source->service, 0);

-- 
2.53.0

