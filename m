From: Maoyi Xie <maoyixie.tju@gmail.com>
Subject: [PATCH v2 0/2] iio: magnetometer: hmc5843: mask the rate code and
 use bitfield macros
Date: Sat, 12 Dec 2026 16:31:19 +0800
Message-Id: <20261212-hmc5843-rate-mask-v2-0-bbe4785cff0a@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAFcGHWsC/32OQQ6CMBBFr0K6dgxtrTSuuIdh0daBVi2YDhIN4
 e5SXJq4fJM3L39mhCkgsVMxs4RToDD0K4hdwZw3fYcQLiszUYojF2UFPjqlDxKSGRGioRuUUqH
 iWFmrNVv/Hgnb8Nqa5+bL9LRXdGMOZcMaQrDJ9M7n028yC1n0gcYhvbd1E8/Bf0MmDhwEOi21a
 qWtdN1FE+57N0TWLMvyAWGwZsvtAAAA
X-Change-ID: 20261207-hmc5843-rate-mask-035e51e7bb88
To: Jonathan Cameron <jic23@kernel.org>
Cc: Praveen Kakkolangara <praveen.kakkolangara@aumovio.com>, 
 =?utf-8?q?Nuno_S=C3=A1?= <nuno.sa@analog.com>, 
 Andy Shevchenko <andy@kernel.org>, David Lechner <dlechner@baylibre.com>, 
 linux-iio@vger.kernel.org, Maoyi Xie <maoyixie.tju@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797064279; l=705;
 i=maoyixie.tju@gmail.com; s=20261205; h=from:subject:message-id;
 bh=Da5lUoSaPV8m5w/upbChVb1wlh3g6aQ2prydnBLyI4s=;
 b=6c1El/GFURhUhs5WJ/MCPgf9BhKEB6AFrU8aNicp5K2FBrR2KOWYloAx7Pw+v04jcfhDLk1c9
 LaO/XXiXK33A0tZ0D/JbckJfNIKRGQ74HcoWj2gd4VaUVgS1DPHKmPL
X-Developer-Key: i=maoyixie.tju@gmail.com; a=ed25519;
 pk=ydzJ0f1uQvj5L6EhJ06HNQgqdJc9AbK3VpVFt+TW8R8=
X-Endpoint-Received: by B4 Relay for maoyixie.tju@gmail.com/20261205 with auth_id=1755
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This is the fix from v1 and the follow-up suggested in its review.

Changes in v2:
- Patch 1 uses FIELD_GET() and includes <linux/bitfield.h>.
- Patch 2 is new.

v1: https://lore.kernel.org/all/20261207-hmc5843-rate-mask-v1-1-2ec8385f3b78@gmail.com/
---
Maoyi Xie (2):
      iio: magnetometer: hmc5843: mask the rate code in hmc5843_read_raw()
      iio: magnetometer: hmc5843: use FIELD_GET() and FIELD_PREP()

 drivers/iio/magnetometer/hmc5843_core.c | 13 +++++++------
 1 file changed, 7 insertions(+), 6 deletions(-)
---
base-commit: fba506008a5b548ad2708bc2765a039cb00a47ab
change-id: 20261207-hmc5843-rate-mask-035e51e7bb88

Best regards,
-- 
Maoyi Xie <maoyixie.tju@gmail.com>

