From: Logan Larsen <logantolarsen@gmail.com>
Date: Tue, 01 Dec 2026 00:13:10 -0700
Subject: [PATCH] i2c: acpi: Force ELAN2514 touchscreens to 100 kHz
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261201-i2c-acpi-elan2514-100khz-v1-1-6683009dadfc@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yWMyw7CIBBFf6WZtRMBxRh/xXQx4FDGB22gGmPTf
 xd0eW7uOQsUzsIFTt0CmV9SZEwV9KYDHykNjHKpDEaZgzZKoxiP5CdBvlMyVu9RK3WLH/TkXNg
 5ewxsoepT5iDvX/rc/7k83ZX93Hrt4agwukzJxzaNWQZJ2weVmTOs6xfh2gmanAAAAA==
X-Change-ID: 20261201-i2c-acpi-elan2514-100khz-cabbf3b58fe5
To: Andi Shyti <andi.shyti@kernel.org>, 
 Mika Westerberg <westeri@kernel.org>
Cc: linux-i2c@vger.kernel.org, linux-acpi@vger.kernel.org, 
 Logan Larsen <logantolarsen@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796109191; l=3051;
 i=logantolarsen@gmail.com; s=20261201; h=from:subject:message-id;
 bh=zUe4UuTRLOnFz7jzodAwSfprmzpTRUyWs/jZMzKgxUk=;
 b=4Xs/Lj3DehAkhP2CBgLPLp4K7Hr3/zAUki/5V84DsGcCTmxdzBWwqDUEAjDaarEgMJ74cyEgY
 Q/IFMCeYX3eCIBxnBhflmkgZVX8KjwPS42nFrPSskUcRuWVfs4FKsSI
X-Developer-Key: i=logantolarsen@gmail.com; a=ed25519;
 pk=isX9v/tHZlhs5LrkZzQEfSNbUXQN2ktAp/84vn1vVi8=
X-Endpoint-Received: by B4 Relay for logantolarsen@gmail.com/20261201 with auth_id=1709
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The ELAN2514 touchscreen (HID ID 04F3:43EF) with pen support on the HP
OmniBook X Flip Laptop 16-as0xxx (BIOS F.20, 04/27/2026) is connected
to the Lunar Lake I2C #4 controller (8086:a850, \_SB.PC00.I2C4). The
DSDT picks the bus speed in TPL1._INI from a BIOS NVS variable, and the
BIOS selects 400 kHz.

At 400 kHz pen input is badly broken. i2c-hid frequently reads a
corrupted length header and drops the report:

  i2c-ELAN2514:00: i2c_hid_get_input: incomplete report (67/7167)

With Arch Linux's 7.3.6 kernel, during 45 seconds of continuous drawing
the pen delivered 22 reports/s, with 258 gaps longer than 50 ms, 273
position jumps of more than 4% of the screen diagonal and 102 of the
above errors. Forcing 1 MHz was no better than 400 kHz.

Add ELAN2514 to i2c_acpi_force_100khz_device_ids so that it operates at
100 kHz.

With this patch on v7.4-rc5 the kernel reports

  DSDT uses known not-working I2C bus speed 400000, forcing it to 100000

and the controller runs in Standard Mode (100 kHz). In the same test the
pen delivered 150 reports/s over 17 seconds in range, with 11 gaps
longer than 50 ms (at most 117 ms), no position jumps and none of the
above errors. Finger input is unaffected.

AI disclosure: this contribution is entirely AI-generated. The AI coding
assistant Claude Code (model Claude Opus 5.5) did all of the technical
work: it diagnosed the problem, wrote the test harness and an ACPI
override used during the investigation, found the existing quirk table,
wrote this patch, built and tested the patched kernel, analysed the
results and wrote this changelog. The submitter did not write any of
the code or text. They only prompted the assistant (roughly: "fix the
pen on this laptop", "finger touch stops working after using the pen",
"make this fix mergeable into the mainline kernel"), ran the commands
that needed root and used the pen and the touchscreen during the
measurements.

Signed-off-by: Logan Larsen <logantolarsen@gmail.com>
---
The 400 kHz and 100 kHz numbers in the changelog come from different
kernels (Arch Linux 7.3.6 and v7.4-rc5 with this patch). To rule out a
kernel-version effect: on CachyOS 7.3.6, with the bus forced to 100 kHz
through an ACPI table override instead of this patch, the same test gave
146 reports/s, no position jumps and 2 "incomplete report" errors over
39 seconds of pen use.
---
 drivers/i2c/i2c-core-acpi.c | 1 +
 1 file changed, 1 insertion(+)

diff --git a/drivers/i2c/i2c-core-acpi.c b/drivers/i2c/i2c-core-acpi.c
index 84841ed13..dc8ab57e6 100644
--- a/drivers/i2c/i2c-core-acpi.c
+++ b/drivers/i2c/i2c-core-acpi.c
@@ -377,6 +377,7 @@ static const struct acpi_device_id i2c_acpi_force_100khz_device_ids[] = {
 	{ .id = "ELAN0678" },
 	{ .id = "ELAN06FA" },
 	{ .id = "ELAN1300" },
+	{ .id = "ELAN2514" },
 	{ }
 };
 

---
base-commit: 19cc08c1a6a650f8e54c0461ff198be6448f425d
change-id: 20261201-i2c-acpi-elan2514-100khz-cabbf3b58fe5

Best regards,
--  
Logan Larsen <logantolarsen@gmail.com>

