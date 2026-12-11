From: Dickson Wu <dickson.wu@certik.com>
Subject: [PATCH 6.1.y 0/2] Two security fixes for 6.1.y
Date: Fri, 11 Dec 2026 09:32:28 +0000
Message-Id: <20261211-btrfs-alsa-61-v1-0-93d2ccb0b18c@certik.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
X-B4-Tracking: v=1; b=H4sIACzDG2sC/1WNwQ6CMBBEf4Xs2UVasCH+CvGwLYvUkGK61WgI/
 26rJ4/zMvNmA+HoWeBcbRD56cWvIQd1qMDNFK6MfswZdKON0kqhTXESpEUIjcIT9X1n26Yj10L
 e3CNP/vX1DWBqVb/h8sPysDd2qbhK0ZIw2kjBzQUJhzGt64KFH/8+YN8/JyyxBqYAAAA=
X-Change-ID: 20261211-btrfs-alsa-61-5a884b304ac3
To: stable@vger.kernel.org
Cc: Qu Wenruo <wqu@suse.com>, David Sterba <dsterba@suse.com>, 
 linux-btrfs@vger.kernel.org, cassiogabrielcontato@gmail.com, 
 Takashi Iwai <tiwai@suse.de>, linux-sound@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796981548; l=959;
 i=dickson.wu@certik.com; s=dickson-b4; h=from:subject:message-id;
 bh=mIHk8LCEdz4Zd5nR0/mcRUoBhNPL/pNCaalYE5d20Uw=;
 b=xawQ9jYYKNoAojF1JVPlnbioV44CLglwgOFmi3E48bKlqFuVwPt5Gp4mSzx2xAn1udIhIWO8u
 bfiofa42dmwAIKPDbukHGUcIx7paKEmNB0odOPVJTzSyilfbrbd5mEt
X-Developer-Key: i=dickson.wu@certik.com; a=ed25519;
 pk=fxH7FS4FdojeJSGLJzgKdfO51Rvr4EW30yinj2mc1vg=
X-Endpoint-Received: by B4 Relay for dickson.wu@certik.com/dickson-b4 with auth_id=1647
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Two fixes that 6.6.y and newer already carry, both adapted to
6.1.y. Each patch notes the difference and the tests that ran on
v6.1.194.

1. btrfs: ensure no dirty metadata is written back for an fs with
   errors (CVE-2025-40303)
2. ALSA: pcm: oss: Fix setup list UAF on proc write error

The backport and the test runs were prepared with AI coding tools
(OpenAI Codex agents, with review by Claude). I went over the result
before signing off.

---
Cássio Gabriel (1):
      ALSA: pcm: oss: Fix setup list UAF on proc write error

Qu Wenruo (1):
      btrfs: ensure no dirty metadata is written back for an fs with errors

 fs/btrfs/disk-io.c       |  9 +++++++++
 sound/core/oss/pcm_oss.c | 21 +++++++++++++--------
 2 files changed, 22 insertions(+), 8 deletions(-)
---
base-commit: 4560fa720c48d7341a248bbd0d722db71ba6b421
change-id: 20261211-btrfs-alsa-61-5a884b304ac3

Best regards,
--  
Dickson Wu <dickson.wu@certik.com>

