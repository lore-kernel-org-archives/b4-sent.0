From: Matt Moeller <matthew.moeller@kinze.com>
Subject: [PATCH 0/2] leds: Fix IS31FL3293 reset and leds-group-multicolor
 overflow
Date: Wed, 02 Dec 2026 11:34:53 -0600
Message-Id: <20261202-for-upstream-v1-0-709b6da8706b@kinze.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yWM3Q6CMAyFX4X02ka3iJm+iuFiP0VmdJB2GBLCu
 7PhTXO+k9NvBSGOJPBoVmD6RYljKqBODfjBphdhDIVBX/RNlYP9yDhPkpnsF69ta1TQZIy+Q3m
 ZmPq4HLpn92eZ3Zt8ro66cFYIHdvkh1p9KMi5KmvAREuGbdsB4q5vB5UAAAA=
X-Change-ID: 20261202-for-upstream-45581d2e8829
To: Lee Jones <lee@kernel.org>, Pavel Machek <pavel@kernel.org>, 
 Griffin Kroah-Hartman <griffin@kroah.com>, Daniel Mack <daniel@zonque.org>, 
 Jean-Jacques Hiblot <jjhiblot@traphandler.com>
Cc: linux-leds@vger.kernel.org, linux-kernel@vger.kernel.org, 
 stable@vger.kernel.org, Matt Moeller <matthew.moeller@kinze.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796232915; l=1159;
 i=matthew.moeller@kinze.com; s=20261202; h=from:subject:message-id;
 bh=2Ee28NCBtSps3NgnRvhBYxMro4TIBsXCYvGA5oZpfuw=;
 b=/6WaWmVhfn1smCly4Nju7i1k6e4v327PwkBJF+QDfUFJpOpd+umIrtyIOcxgMS1wb9C6do/aY
 wg0LAX11CCAAHcOZFgAs+/UmNndj+clk9fVWgN11TigVK7Uvk+sJLD0
X-Developer-Key: i=matthew.moeller@kinze.com; a=ed25519;
 pk=JySOK4I4nq7IdjCTDrJ2bfdeioLfzUkXqkJX1bcv9Hc=
X-Endpoint-Received: by B4 Relay for matthew.moeller@kinze.com/20261202 with auth_id=1722
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Two fixes found while bringing up an IS31FL3293 RGB status LED grouped
with leds-group-multicolor (three 12-bit channels, max_brightness 4095).

Patch 1: the IS31FL3293 reset register is 0x3f, not 0x3c, so the driver
never reset the chip and a bootloader-configured mode stayed in effect.

Patch 2: leds_gmc_set() overflows unsigned int once LED brightness goes
past 8 bits, sending wrapped values to the LEDs.

Both were tested on an AM335x board on 6.1.182 with the IS31FL3293
support backported; on this tree (for-leds-next) they were build-tested
only (ARM, W=1).

The problems were found and the fixes written with help from Claude
(Anthropic).

---
Matt Moeller (2):
      leds: is31fl32xx: Fix the IS31FL3293 reset register
      leds: rgb: leds-group-multicolor: Fix overflow with high max_brightness

 drivers/leds/leds-is31fl32xx.c           | 2 +-
 drivers/leds/rgb/leds-group-multicolor.c | 7 +++++--
 2 files changed, 6 insertions(+), 3 deletions(-)
---
base-commit: 6881bcee6db3a7a3f9ff2b5ff01a1b43ee97bc83
change-id: 20261202-for-upstream-45581d2e8829

Best regards,
--  
Matt Moeller <matthew.moeller@kinze.com>

