From: Suyuan Wang <shyckless@gmail.com>
Subject: [PATCH 0/4] clocksource/drivers: sh: Clean up after failed probes
Date: Thu, 10 Dec 2026 14:27:46 +0000
Message-Id: <20261210-sh-timers-v1-0-b3725a0b28cd@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAOK2GmsC/yXMSQqAMAxA0atI1hbaCnW4irhwSG0EBxoVQXp3q
 y4ffP4NjJ6QoUpu8HgS07pEqDSB3rXLiIKGaNBSG6WVFOzETjN6FmU7ZNZKUxiTQ+w3j5au71U
 3v/noJuz3dwAhPESADGBtAAAA
X-Change-ID: 20261210-sh-timers-9ad3ff068667
To: daniel.lezcano@kernel.org, tglx@kernel.org
Cc: niklas.soderlund+renesas@ragnatech.se, linux-kernel@vger.kernel.org, 
 damm@opensource.se, linux-renesas-soc@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796912867; l=1053;
 i=shyckless@gmail.com; s=default; h=from:subject:message-id;
 bh=mcTnNVu178EO2jN8CYUdu5gZZfSLEGZtSbyUye1LLjo=;
 b=BIGtEBtcVwtBTly2FTg/jYCqicgCX0mSTeM4s3r2IyGtpFAamKxwHu+AvxCHqLzEs26eEuhCV
 6KAaAfTK+T6BMBpmcHDCVbpzcLed6D9ejlDPzoItEUy6eRGX7u+Jg8V
X-Developer-Key: i=shyckless@gmail.com; a=ed25519;
 pk=pMtccVGiWES3bV+7YBFuBclkvq2n2HBHQ5azaBrK2lY=
X-Endpoint-Received: by B4 Relay for shyckless@gmail.com/default with auth_id=1498
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

sh_cmt_probe(), sh_mtu2_probe() and sh_tmu_probe() enable runtime PM
for non-early devices at the start, but don't disable it again when a
later step fails. The next probe then hits an unbalanced
pm_runtime_enable(). Patches 1-3 fix that, the same way in each driver.

Patch 4 fixes sh_tmu_setup(): since the clock is kept enabled after
probe, its error paths unprepare a clock that is still enabled.

Found with a static analysis tool and checked by hand. Compile tested
on arm (W=1); I don't have the hardware.

---
Suyuan Wang (4):
      clocksource/drivers/sh_cmt: Disable runtime PM on probe failure
      clocksource/drivers/sh_mtu2: Disable runtime PM on probe failure
      clocksource/drivers/sh_tmu: Disable runtime PM on probe failure
      clocksource/drivers/sh_tmu: Disable clock on sh_tmu_setup() error paths

 drivers/clocksource/sh_cmt.c  | 13 ++++++++++---
 drivers/clocksource/sh_mtu2.c | 13 ++++++++++---
 drivers/clocksource/sh_tmu.c  | 17 +++++++++++++----
 3 files changed, 33 insertions(+), 10 deletions(-)

