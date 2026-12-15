From: Minase Ray <nemu1.2500.o.o@gmail.com>
Subject: [PATCH 0/2] power: supply: bq25980: Fix input current limit
 handling
Date: Tue, 15 Dec 2026 21:48:07 +0900
Message-Id: <20261215-bq25980-input-limits-v1-0-cbf56ca8fedc@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQ6CMBBA0auQWTtJW8JQvYphATjFMVqhU4wJ4
 e5WXb7F/xsoJ2GFU7VB4peoPGOBPVQwXvs4McqlGJxxZJ1tcFhcc/QGJc5rxrs8JCvW3odALVF
 PBko6Jw7y/m3P3d+6Djce8/cF+/4BIMUxKXgAAAA=
X-Change-ID: 20261215-bq25980-input-limits-388ff6766a60
To: Sebastian Reichel <sre@kernel.org>
Cc: linux-pm@vger.kernel.org, Minase Ray <nemu1.2500.o.o@gmail.com>, 
 stable@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797338887; l=1201;
 i=nemu1.2500.o.o@gmail.com; s=20261215; h=from:subject:message-id;
 bh=ve2jFdea7EggtUFCGqsganqezLkN2S3b9APm400Fw1M=;
 b=qcSqxWjOSiHEzMIK0hLDY3fjbOsWkjYkFIY35fLaR6fRDJPs8XxdnF4msNA0C+V22YinQG0XD
 mRPzWd/ax4dCl1s/URYyfi48RetzqzXR+i7MQSVzAW3rpoSh9vgs7pc
X-Developer-Key: i=nemu1.2500.o.o@gmail.com; a=ed25519;
 pk=9wd0CUTSeF6wZ8XfZxKudI3ko8o+Fe2XFmlv3pc3Q4M=
X-Endpoint-Received: by B4 Relay for nemu1.2500.o.o@gmail.com/20261215 with auth_id=1884
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Both issues affect the input current limit handling of the bq25980
charger family.

Patch 1 replaces the switched capacitor and bypass minimum limits that
were set to the switched capacitor maximum with the lowest value the
register can encode (BQ25980_BUSOCP_MIN_uA). Without this, probing
BQ25975 or BQ25960 fails with -EINVAL when the device tree does not set
the limits, and BQ25980 rejects limits below 3.75 A in switched
capacitor mode.

Patch 2 swaps the bypass and switched capacitor maximum clamps in
bq25980_set_input_curr_lim(). The limits were applied to the wrong
modes, allowing switched capacitor limits above the hardware maximum
and unnecessarily reducing valid bypass limits.

Signed-off-by: Minase Ray <nemu1.2500.o.o@gmail.com>
---
Minase Ray (2):
      power: supply: bq25980: Fix minimum BUSOCP limits
      power: supply: bq25980: Fix swapped input current limit clamps

 drivers/power/supply/bq25980_charger.c | 12 ++++++------
 1 file changed, 6 insertions(+), 6 deletions(-)
---
base-commit: 18bc3012f24ca15c0650f707cbaf55e49d3d64f8
change-id: 20261215-bq25980-input-limits-388ff6766a60

Best regards,
--  
Minase Ray <nemu1.2500.o.o@gmail.com>

