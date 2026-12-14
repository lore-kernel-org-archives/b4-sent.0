From: Cryolitia PukNgae <cryolitia.pukngae@linux.dev>
Date: Mon, 14 Dec 2026 11:37:31 +0800
Subject: [PATCH v4 1/4] ALSA: usb-audio: report mixer resolution in procfs
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261214-sound-rfc-v4-1-80db4d88122d@linux.dev>
References: <20261214-sound-rfc-v4-0-80db4d88122d@linux.dev>
In-Reply-To: <20261214-sound-rfc-v4-0-80db4d88122d@linux.dev>
To: Jaroslav Kysela <perex@perex.cz>, Takashi Iwai <tiwai@suse.com>, 
 Jonathan Corbet <corbet@lwn.net>, Shuah Khan <skhan@linuxfoundation.org>, 
 Randy Dunlap <rdunlap@infradead.org>
Cc: linux-sound@vger.kernel.org, linux-kernel@vger.kernel.org, 
 linux-doc@vger.kernel.org, Chris Chiu <chris.chiu@canonical.com>, 
 zhanjun@uniontech.com, kernel@uniontech.com, 
 =?utf-8?q?=C3=89tienne_Robert?= <etiennerobert33@gmail.com>, 
 Cryolitia PukNgae <cryolitia.pukngae@linux.dev>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797219453; l=1539;
 i=cryolitia.pukngae@linux.dev; s=20260401; h=from:subject:message-id;
 bh=CQJuw16YJ6JZd8IXvKcXD1x51GXMcRsMK91fYo58EBo=;
 b=qOItRvusRVdGLDu4B2W0As8VfI6VGk7pCEVKg+IG28hOdFb4UbJEVOpRq7qVFikTTf2tuPJ6S
 dqN9Sk0HWdYBfDTUi3PbKTHnHXTXgtoNeLwke0AAqXWos51cgfbfS6o
X-Developer-Key: i=cryolitia.pukngae@linux.dev; a=ed25519;
 pk=kF6wBkp7j9167keuk8Q9RvPgMRPuHlJztbLy0vbJ3K0=
X-Endpoint-Received: by B4 Relay for cryolitia.pukngae@linux.dev/20260401 with auth_id=712
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The usbmixer proc file reports the minimum and maximum values of each
mixer control, but not its resolution. This makes it difficult to work
out which raw USB volume value corresponds to a given ALSA mixer step.

Include the resolution in the range dump to help diagnose devices with
broken mixer volume ranges. Hold the mixer mutex while dumping the
control so that the range is consistent with lazy initialization.

Signed-off-by: Cryolitia PukNgae <cryolitia.pukngae@linux.dev>
---
 sound/usb/mixer.c | 9 +++++++--
 1 file changed, 7 insertions(+), 2 deletions(-)

diff --git a/sound/usb/mixer.c b/sound/usb/mixer.c
index bc1bdd5c43f5..cbc91746c619 100644
--- a/sound/usb/mixer.c
+++ b/sound/usb/mixer.c
@@ -3727,12 +3727,17 @@ static void snd_usb_mixer_dump_cval(struct snd_info_buffer *buffer,
 		[USB_MIXER_U32] = "U32",
 		[USB_MIXER_BESPOKEN] = "BESPOKEN",
 	};
+
+	guard(mutex)(&list->mixer->lock);
+
 	snd_iprintf(buffer, "    Info: id=%i, control=%i, cmask=0x%llx, "
 			    "channels=%i, type=\"%s\"\n", cval->head.id,
 			    cval->control, cval->cmask, cval->channels,
 			    val_types[cval->val_type]);
-	snd_iprintf(buffer, "    Volume: min=%i, max=%i, dBmin=%i, dBmax=%i\n",
-			    cval->min, cval->max, cval->dBmin, cval->dBmax);
+	snd_iprintf(buffer,
+		    "    Volume: min=%i, max=%i, dBmin=%i, dBmax=%i, res=%i\n",
+			    cval->min, cval->max, cval->dBmin, cval->dBmax,
+			    cval->res);
 }
 
 static void snd_usb_mixer_proc_read(struct snd_info_entry *entry,

-- 
2.56.1

