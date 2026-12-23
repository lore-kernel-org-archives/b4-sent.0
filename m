From: Weidong Wang <weidongw@illinois.edu>
Date: Tue, 22 Dec 2026 18:57:07 -0600
Subject: [PATCH] ASoC: wm5100: Fix FLL2 register base in wm5100_set_fll()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261222-kbug-l2501r-v1-1-10db5adb7950@illinois.edu>
X-B4-Tracking: v=1; b=H4sIAGIcK2sC/yXMTQ5AMBBA4as0s9ZEJ37CVcSiZcogSItIxN0Vy
 2/x3gWeHJOHUlzg6GDPyxygIgFNr+eOJLfBgDFmChHlaPZOTpjGyklKlC1MlpLOEUKxOrJ8fre
 q/u13M1CzvQu47wfA5ojHbwAAAA==
X-Change-ID: 20261222-kbug-l2501r-e41f9b65ea72
To: Liam Girdwood <lgirdwood@gmail.com>, Mark Brown <broonie@kernel.org>
Cc: Jaroslav Kysela <perex@perex.cz>, Takashi Iwai <tiwai@suse.com>, 
 patches@opensource.cirrus.com, linux-sound@vger.kernel.org, 
 Weidong Wang <weidongw@illinois.edu>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797987426; l=1471;
 i=weidongw@illinois.edu; s=20261108; h=from:subject:message-id;
 bh=wCryMhqXJ+c7Ecf2W9GID2YaPZK7zeZtRuAO155FNDQ=;
 b=QUtOqIyT/+O23/DBIttEANsCfmJ+aCLelO5GqVj4rXVn/Rzbh5fWuo13/3IxZbh/Rvvhmnphn
 5QiIt4rQK+cDngbWoK7Wv5tGLRD5bhOfhA2ZZ06L7OxkoHfQDn2ISM2
X-Developer-Key: i=weidongw@illinois.edu; a=ed25519;
 pk=DR2S1xPEa5sELrWPfOpvUphJQ2VHC+MDc/wJavE/ifg=
X-Endpoint-Received: by B4 Relay for weidongw@illinois.edu/20261108 with auth_id=1449
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

wm5100_set_fll() addresses the FLL registers as base + N, with base + 1
being FLLn_CONTROL_1. FLL2 sets base from WM5100_FLL2_CONTROL_2 instead
of WM5100_FLL2_CONTROL_1, so every FLL2 write lands one register too
high and FLL2 is never enabled. Use WM5100_FLL2_CONTROL_1 - 1 as FLL1
does.

Found by a static analysis tool.

Fixes: 6d4baf084f4d ("ASoC: Add WM5100 driver")
Signed-off-by: Weidong Wang <weidongw@illinois.edu>
---
The fix and the changelog were drafted with AI assistance (Claude Code,
with a second review by OpenAI Codex), then reviewed by the submitter.

Testing:
- Compile-tested on x86_64 (allmodconfig, W=1):
  sound/soc/codecs/wm5100.o; no new warnings.
- checkpatch.pl --strict: no errors or warnings.
---
 sound/soc/codecs/wm5100.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/sound/soc/codecs/wm5100.c b/sound/soc/codecs/wm5100.c
index 05e3f8a6bf99..a6bca6ccf47c 100644
--- a/sound/soc/codecs/wm5100.c
+++ b/sound/soc/codecs/wm5100.c
@@ -1782,7 +1782,7 @@ static int wm5100_set_fll(struct snd_soc_component *component, int fll_id, int s
 		break;
 	case WM5100_FLL2:
 		fll = &wm5100->fll[1];
-		base = WM5100_FLL2_CONTROL_2 - 1;
+		base = WM5100_FLL2_CONTROL_1 - 1;
 		lock = WM5100_FLL2_LOCK_STS;
 		break;
 	default:

---
base-commit: 13ad872349939d516e1ffd3d7d81ff7fb6b9b91e
change-id: 20261222-kbug-l2501r-e41f9b65ea72

Best regards,
--  
Weidong Wang <weidongw@illinois.edu>

