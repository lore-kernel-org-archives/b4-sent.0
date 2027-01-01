From: Yaqoub Dabyaza <24bit192khz@proton.me>
Date: Fri, 01 Jan 2027 12:57:40 +0000
Subject: [PATCH] ACPI: battery: Do not call a battery with unknown design
 capacity full
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270101-battery-full-v1-1-11f53513a419@proton.me>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yWM0QrCMAxFf2Xk2UAzlIG/Ij40Xeois0rTDWXs3
 2318VzuORuYZBWDc7dBllVNn6kCHToIk083QR0rQ+/6wZEjZF+K5A/GZZ5RZDzSQCeOxFCVV5a
 o71/ucv2zLXyXUFqjPdibIGefwtSmh7dag33/AowRPFSJAAAA
X-Change-ID: 20270101-battery-full-eed41715bf1b
To: rafael@kernel.org
Cc: linux-kernel@vger.kernel.org, lenb@kernel.org, 
 linux-acpi@vger.kernel.org, Yaqoub Dabyaza <24bit192khz@proton.me>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798808264; l=1999;
 i=24bit192khz@proton.me; s=24bit; h=from:subject:message-id;
 bh=lvFojRzSICBe9wxEH0fQte8UlI4zz9H2lZnkrvsZkKQ=;
 b=qwFQRIsc231/BIi15ArzISH0+7gT4dyKk6+W67uIV66eIABYwvkOhszT0DP6xpnv46xCfa6oy
 3Mikpb6eo8FB+t5hBcIZI7mXHNpZ/8pinMPjEY6IGP+FNvBpdgcksg9
X-Developer-Key: i=24bit192khz@proton.me; a=ed25519;
 pk=s2P2PdTm+lEwqqr+WIyy3Z8WFGguaY7NAOn0x8bVLy8=
X-Endpoint-Received: by B4 Relay for 24bit192khz@proton.me/24bit with auth_id=2074
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

If the charge is not equal to the last full charge, acpi_battery_is_full()
falls back to "design capacity <= current capacity". A design capacity
that the firmware does not know is 0xffffffff, which is -1 in the int it
is stored in and thus less than any charge. A design capacity of 0 is
less than any charge as well. The battery is then reported as "Full" at
every charge level as soon as it is idle.

Use the fallback only with a valid design capacity.

Seen on a ThinkPad X380 Yoga with coreboot. Reproduced in QEMU with an
SSDT that describes an idle battery at 49 %: if the design capacity is
0xffffffff or 0, the status is "Full" without this patch and "Not
charging" with it. The status of batteries with a valid design capacity
does not change, also if the charge is over the design capacity.

The problem was found, and the fix, the test and this text were written,
with the help of an AI coding assistant (Claude Code).

Fixes: 2835f327bd12 ("ACPI: battery: Accept charges over the design capacity as full")
Signed-off-by: Yaqoub Dabyaza <24bit192khz@proton.me>
---
The patch is based on Linus' tree of 1 January 2027.
---
 drivers/acpi/battery.c | 3 ++-
 1 file changed, 2 insertions(+), 1 deletion(-)

diff --git a/drivers/acpi/battery.c b/drivers/acpi/battery.c
index ab1a7a0db..cac9e7c53 100644
--- a/drivers/acpi/battery.c
+++ b/drivers/acpi/battery.c
@@ -175,7 +175,8 @@ static bool acpi_battery_is_full(struct acpi_battery *battery)
 		return true;
 
 	/* fallback to using design values for broken batteries */
-	return battery->design_capacity <= battery->capacity_now;
+	return ACPI_BATTERY_CAPACITY_VALID(battery->design_capacity) &&
+	       battery->design_capacity <= battery->capacity_now;
 }
 
 static int acpi_battery_is_charged(struct acpi_battery *battery)

---
base-commit: 4282ca8931bb8199f569bb2bb46752b22b6b31f4
change-id: 20270101-battery-full-eed41715bf1b

Best regards,
--  
Yaqoub Dabyaza <24bit192khz@proton.me>

