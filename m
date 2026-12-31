From: Aaron Kling <webgeek1234@gmail.com>
Subject: [PATCH v2 0/6] ASoC: codecs: aw88166: fixes and cleanup
Date: Thu, 31 Dec 2026 17:39:26 -0600
Message-Id: <20261231-aw88166-cleanup-v2-0-b968f5d8a411@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/3XNTQ6DIBBA4auQWUvDEKHUlfdoXCCOOol/gda2M
 dy9qftu3+J7BySKTAkqcUCknROvC1RCFwLC6JeBJHdQCdBKW3XTRvqXc2itDBP55bnJzngssSV
 r0EMhYIvU8/sU700hYOT0WOPnHOz4q/+tHaWSiP21DK3pSbt6mD1Pl7DO0OScvym2GhWuAAAA
X-Change-ID: 20260925-aw88166-cleanup-d5a141be651a
To: Liam Girdwood <lgirdwood@gmail.com>, Mark Brown <broonie@kernel.org>, 
 Jaroslav Kysela <perex@perex.cz>, Takashi Iwai <tiwai@suse.com>, 
 Weidong Wang <wangweidong.a@awinic.com>
Cc: linux-sound@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Val Packett <val@packett.cool>, Aaron Kling <webgeek1234@gmail.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798760372; l=1390;
 i=webgeek1234@gmail.com; s=20250217; h=from:subject:message-id;
 bh=mNy6742D8alhtD7ODxLD6w9JiWOhVEXMhq49ePtrvVI=;
 b=k9mXmOd+TBwUmuJJLzHSW2hj82YLs6RFjYOBBUOrFAyfYe7lst4fs700k1cw/QaGWdxoqO0Aw
 VrfL7vQfGt8ChPz9uT5q9wNPs0hkuxNfuCEsZWi9G6HEdfcZGLb2Lp4
X-Developer-Key: i=webgeek1234@gmail.com; a=ed25519;
 pk=TQwd6q26txw7bkK7B8qtI/kcAohZc7bHHGSD7domdrU=
X-Endpoint-Received: by B4 Relay for webgeek1234@gmail.com/20250217 with auth_id=342
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The driver was merged in a very downstream-centric manner. This series
copies the changes from Val Packetts series [0] cleaning up the aw88261
driver. This makes the driver notably more usable on the AYN and Retroid
Pocket QCS8550 devices, as well as the AYN Odin 3.

[0] https://lore.kernel.org/linux-sound/20260529200550.529719-1-val@packett.cool/

---
Changes in v2:
- Add based-on tags to all patches, to establish existing use of these
  changes in another driver.
- Add more details to the commit message for patch 5
- Rename playback volume control in patch 6
- Link to v1: https://lore.kernel.org/r/20260925-aw88166-cleanup-v1-0-11f74cb5fe28@gmail.com

---
Aaron Kling (6):
      ASoC: codecs: aw88166: support changing sample rate and bit width
      ASoC: codecs: aw88166: add TDM support
      ASoC: codecs: aw88166: reduce log spam
      ASoC: codecs: aw88166: remove fade in/out on start/stop
      ASoC: codecs: aw88166: remove async start
      ASoC: codecs: aw88166: make volume control usable

 sound/soc/codecs/aw88166.c | 592 +++++++++++++++++++++++++--------------------
 sound/soc/codecs/aw88166.h | 180 +++++++++++++-
 2 files changed, 501 insertions(+), 271 deletions(-)
---
base-commit: 7fb701e686ca2395cb196a473617499557d0e56c
change-id: 20260925-aw88166-cleanup-d5a141be651a

Best regards,
-- 
Aaron Kling <webgeek1234@gmail.com>

