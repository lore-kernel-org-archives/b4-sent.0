From: Matt Moeller <matthew.moeller@kinze.com>
Date: Wed, 02 Dec 2026 11:34:54 -0600
Subject: [PATCH 1/2] leds: is31fl32xx: Fix the IS31FL3293 reset register
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261202-for-upstream-v1-1-709b6da8706b@kinze.com>
References: <20261202-for-upstream-v1-0-709b6da8706b@kinze.com>
In-Reply-To: <20261202-for-upstream-v1-0-709b6da8706b@kinze.com>
To: Lee Jones <lee@kernel.org>, Pavel Machek <pavel@kernel.org>, 
 Griffin Kroah-Hartman <griffin@kroah.com>, Daniel Mack <daniel@zonque.org>, 
 Jean-Jacques Hiblot <jjhiblot@traphandler.com>
Cc: linux-leds@vger.kernel.org, linux-kernel@vger.kernel.org, 
 stable@vger.kernel.org, Matt Moeller <matthew.moeller@kinze.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796232915; l=1650;
 i=matthew.moeller@kinze.com; s=20261202; h=from:subject:message-id;
 bh=WmMYKLinl1fBgft4DkaxJmnowFDgPwhCJQ6mZ6QOeqk=;
 b=HvLuQ2Eo8cBPwe5nCOJgc9wrNAthMDScIFW+olu+8QEcOcGfFpXR684ZPlNvWTzdB5dFAPdyo
 TN2HeDmN96aAvV/p9bfi+Z7QT8Y+/AtKl+MjosRlUTCmKxF/PMAiZ7D
X-Developer-Key: i=matthew.moeller@kinze.com; a=ed25519;
 pk=JySOK4I4nq7IdjCTDrJ2bfdeioLfzUkXqkJX1bcv9Hc=
X-Endpoint-Received: by B4 Relay for matthew.moeller@kinze.com/20261202 with auth_id=1722
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The IS31FL3293 datasheet (Rev. A, 09/22/2022) lists the Reset Register
at 3Fh; there is no register at 3Ch. Writing the 0xc5 magic to 0x3c
does nothing, so is31fl3293_reset() leaves the chip in whatever state
it was in before probe.

That matters when a bootloader has already set the chip up. On our
board U-Boot turns the status LED on in current-level mode (register
0x02 = 0x2a, current level registers at 0xff); the chip then ignores the
PWM registers this driver writes, and the LED stays white whatever
brightness is set.

Write the magic to 0x3f. On that board, writing 0xc5 to 0x3c leaves
every register as it was, and writing it to 0x3f returns them to their
default values (register 0x02 = 0x00), after which the brightness set
through sysfs reaches the outputs.

The problem was found and this fix written with help from Claude
(Anthropic), and tested on hardware.

Fixes: a18983b95a61 ("leds: is31f132xx: Add support for is31fl3293")
Cc: stable@vger.kernel.org
Signed-off-by: Matt Moeller <matthew.moeller@kinze.com>
---
 drivers/leds/leds-is31fl32xx.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/drivers/leds/leds-is31fl32xx.c b/drivers/leds/leds-is31fl32xx.c
index 513ada8445b4..2abc2d2fb29b 100644
--- a/drivers/leds/leds-is31fl32xx.c
+++ b/drivers/leds/leds-is31fl32xx.c
@@ -45,7 +45,7 @@
 #define IS31FL3293_CL_REG 0x10
 #define IS31FL3293_COLOR_UPDATE_REG 0x27
 #define IS31FL3293_COLOR_UPDATE_MAGIC 0xc5
-#define IS31FL3293_RESET_REG 0x3c
+#define IS31FL3293_RESET_REG 0x3f
 #define IS31FL3293_RESET_MAGIC 0xc5
 #define IS31FL3293_MAX_MICROAMP 20000
 

-- 
2.53.0

