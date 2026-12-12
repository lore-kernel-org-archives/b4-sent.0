From: Andrei Aleksandrov <aladex@gmail.com>
Date: Sat, 12 Dec 2026 11:12:10 +0100
Subject: [PATCH v6 1/3] ALSA: usb-audio: Make the DualSense input handle
 helpers generic
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261212-gsx1000-v6-1-70a833d73e24@gmail.com>
References: <20261212-gsx1000-v6-0-70a833d73e24@gmail.com>
In-Reply-To: <20261212-gsx1000-v6-0-70a833d73e24@gmail.com>
To: Jaroslav Kysela <perex@perex.cz>, Takashi Iwai <tiwai@suse.com>
Cc: Dmitry Torokhov <dmitry.torokhov@gmail.com>, 
 linux-input@vger.kernel.org, linux-sound@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Andrei Aleksandrov <aladex@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797070329; l=1967;
 i=aladex@gmail.com; s=20261127; h=from:subject:message-id;
 bh=dGUFCksRaFJQpm6sSxnPokRZvTDWeboDjbvZUAy1QUQ=;
 b=+eR6AMsnYoldUAfWaE1uSHZguf+7QvVhOup9wqm3082Vvq0C8tqiQR4U+b9ddP3EanmTFMgN4
 EYg7JwOQi7xAH2TjF0WpEjexZFOmMp1ASre3OaEo9G4MQLAjgyUSBM/
X-Developer-Key: i=aladex@gmail.com; a=ed25519;
 pk=BRFQEVGQ1X027TItMW+SIsAtbYscopzlk1EJT8Girkg=
X-Endpoint-Received: by B4 Relay for aladex@gmail.com/20261127 with auth_id=1663
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

snd_dualsense_ih_connect() and snd_dualsense_ih_disconnect() only open
and close an input handle and have nothing specific to the DualSense.
Rename them to snd_usb_ih_connect() and snd_usb_ih_disconnect(), so the
next quirk that listens to an input device can use them instead of a
copy.

No functional change.

Signed-off-by: Andrei Aleksandrov <aladex@gmail.com>
---
 sound/usb/mixer_quirks.c | 13 +++++++------
 1 file changed, 7 insertions(+), 6 deletions(-)

diff --git a/sound/usb/mixer_quirks.c b/sound/usb/mixer_quirks.c
index 4c7d68311f20..cfd6549c1a65 100644
--- a/sound/usb/mixer_quirks.c
+++ b/sound/usb/mixer_quirks.c
@@ -605,9 +605,10 @@ static bool snd_dualsense_ih_match(struct input_handler *handler,
 	return false;
 }
 
-static int snd_dualsense_ih_connect(struct input_handler *handler,
-				    struct input_dev *dev,
-				    const struct input_device_id *id)
+/* Generic input handle connect/disconnect for mixer quirks */
+static int snd_usb_ih_connect(struct input_handler *handler,
+			      struct input_dev *dev,
+			      const struct input_device_id *id)
 {
 	struct input_handle *handle;
 	int err;
@@ -637,7 +638,7 @@ static int snd_dualsense_ih_connect(struct input_handler *handler,
 	return err;
 }
 
-static void snd_dualsense_ih_disconnect(struct input_handle *handle)
+static void snd_usb_ih_disconnect(struct input_handle *handle)
 {
 	input_close_device(handle);
 	input_unregister_handle(handle);
@@ -749,8 +750,8 @@ static int snd_dualsense_jack_create(struct usb_mixer_interface *mixer,
 
 	mei->ih.event = snd_dualsense_ih_event;
 	mei->ih.match = snd_dualsense_ih_match;
-	mei->ih.connect = snd_dualsense_ih_connect;
-	mei->ih.disconnect = snd_dualsense_ih_disconnect;
+	mei->ih.connect = snd_usb_ih_connect;
+	mei->ih.disconnect = snd_usb_ih_disconnect;
 	mei->ih.start = snd_dualsense_ih_start;
 	mei->ih.name = name;
 	mei->ih.id_table = mei->id_table;

-- 
2.56.1

