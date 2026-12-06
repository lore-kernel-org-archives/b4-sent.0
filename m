From: Dickson Wu <dickson.wu@certik.com>
Date: Sun, 06 Dec 2026 16:16:46 +0000
Subject: [PATCH 6.12.y] power: supply: Use
 power_supply_external_power_changed() in __power_supply_changed_work()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261206-psy-guard-612b-v1-1-81b8efd7bc14@certik.com>
X-B4-Tracking: v=1; b=H4sIAG2KFWsC/1WNTQ6CMBBGr0Jm7SCtSUWvQly00xFqTCEdMBLC3
 W115fK9fD8bCKfAAtdqg8SvIGGMGdShAhps7BmDzwy60UbpxuAkK/aLTR4zO9SOqG1PZ2suBLk
 0Jb6H93ewA1MrXa9w+3lZ3INpLmsl6awwumQjDUUJRz+P4xOLP/6/wL5/AJsH7k+pAAAA
X-Change-ID: 20261206-psy-guard-612b-2bcc8837a69c
To: stable@vger.kernel.org
Cc: hdegoede@redhat.com, sebastian.reichel@collabora.com, sre@kernel.org, 
 linux-pm@vger.kernel.org, linux-kernel@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796573805; l=3224;
 i=dickson.wu@certik.com; s=dickson-b4; h=from:subject:message-id;
 bh=BWoJdpFBm3Jn217IONsIx8mUkSmWIBKbWslmOli6CZk=;
 b=TtVHOnQA3u1j6Ao2mTVuRvkrrq24L9UCZg9QwRP3GA2Mv0dnY+kgEfCqO1HHF3uZZxo8itfRm
 kvTIqyAluRNAxIMWNERN60E1GMLWGug+xAxt7y/MbNeGpqzmsQna1P3
X-Developer-Key: i=dickson.wu@certik.com; a=ed25519;
 pk=fxH7FS4FdojeJSGLJzgKdfO51Rvr4EW30yinj2mc1vg=
X-Endpoint-Received: by B4 Relay for dickson.wu@certik.com/dickson-b4 with auth_id=1647
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Hans de Goede <hdegoede@redhat.com>

commit 04d9741493e7a1d17d2109f4c9ea21f3314666b4 upstream.

The power-supply core is designed so that power-supply driver callbacks
such as get_property() and external_power_changed() will not be called
until the power-supply's parent driver's probe() function has completed.

There is a race where power_supply_changed() can be called for a supplier
of a power-supply which is being probed after the device_add() in
__power_supply_register() but before the parent driver's probe() function
has completed. Hitting this race breaks the power-supply core's design
to not call power-supply driver callbacks before probe() completion.

This problem is caused by __power_supply_changed_work() calling
the external_power_changed() directly rather then going through
the power_supply_external_power_changed() helper which correcly checks
psy->use_cnt .

Switch to using power_supply_external_power_changed() to fix this race.

Signed-off-by: Hans de Goede <hdegoede@redhat.com>
Link: https://lore.kernel.org/r/20241215172133.178460-2-hdegoede@redhat.com
Signed-off-by: Sebastian Reichel <sebastian.reichel@collabora.com>
Signed-off-by: Dickson Wu <dickson.wu@certik.com>
---
This is a prerequisite for the CVE-2026-99444 fix 5c1c602463d5
("power: supply: sbs-battery: disable polling before supply teardown"),
whose 6.6.y backport needs it. 6.12.y already has the SBS poll-work
fix (3146e3774517), but its core still calls external_power_changed()
directly from __power_supply_changed_work(), so a supplier event can
reach a supply that is still probing (use_cnt still 0) and queue SBS
polling. 6.18.y and 7.3.y have this commit; 6.12.y does not. Clean
cherry-pick.

Tested on v6.12.120 (no power_supply changes in v6.12.121):
- x86_64 W=1 build of drivers/power/supply/power_supply_core.o, base
  vs patched, no new warnings
- booted base and patched kernels under QEMU/KVM: an sbs-battery on an
  i2c-stub bound, reported status and unbound cleanly, and the
  power_supply kselftest on test_power gave 17 passes, 16 optional
  property skips and no failures on both. The probe-time race itself
  was not reproduced.

The backport and the test runs were prepared with AI coding tools
(OpenAI Codex agents, with review by Claude). I went over the result
before signing off.
---
 drivers/power/supply/power_supply_core.c | 6 ++----
 1 file changed, 2 insertions(+), 4 deletions(-)

diff --git a/drivers/power/supply/power_supply_core.c b/drivers/power/supply/power_supply_core.c
index 9610ea1c341d..0e113f40ff96 100644
--- a/drivers/power/supply/power_supply_core.c
+++ b/drivers/power/supply/power_supply_core.c
@@ -70,10 +70,8 @@ static int __power_supply_changed_work(struct power_supply *pst, void *data)
 {
 	struct power_supply *psy = data;
 
-	if (__power_supply_is_supplied_by(psy, pst)) {
-		if (pst->desc->external_power_changed)
-			pst->desc->external_power_changed(pst);
-	}
+	if (__power_supply_is_supplied_by(psy, pst))
+		power_supply_external_power_changed(pst);
 
 	return 0;
 }

---
base-commit: 9d1a0a88d90ae4f45ec1a123b0a20ffd35ae54e4
change-id: 20261206-psy-guard-612b-2bcc8837a69c

Best regards,
--  
Dickson Wu <dickson.wu@certik.com>

