From: Suyuan Wang <shyckless@gmail.com>
Date: Wed, 09 Dec 2026 06:01:17 +0000
Subject: [PATCH] extcon: ptn5150: Put the orientation switch if getting the
 role switch fails
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261209-ptn5150-v1-1-c29577c25468@gmail.com>
X-B4-Tracking: v=1; b=H4sIAK3uGGsC/yXMQQqAIBCF4avIrBPUUqirRAuzqaaFiVYE0d2zW
 n7wv3dBwkiYoGEXRDwo0eozZMHAzdZPyGnIBiWUkUrUPGxeSy24NlWF1rhBixJyHSKOdH5Pbfc
 77f2CbnvncN8P/u34/GsAAAA=
X-Change-ID: 20261209-ptn5150-5644ea6cd503
To: cw00.choi@samsung.com, krzk@kernel.org, myungjoo.ham@samsung.com
Cc: linux-kernel@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796796077; l=2477;
 i=shyckless@gmail.com; s=default; h=from:subject:message-id;
 bh=HGoX0okpfKqJHP39NnJFvrrxv+VdKyBo/O8YqJOVSHY=;
 b=7lrUaKROUXOyPHNVBh66N1Y3N2n4hvBSJB1CHGfGMi4Oyl3FfFrnmkPq+CTa2tKSmkmOj5aFr
 MRwlUZ5ySn6BnVQUZj4EdWOjIKbYkpJgIBq6+N7H7UF6z2IqYtaKpVJ
X-Developer-Key: i=shyckless@gmail.com; a=ed25519;
 pk=pMtccVGiWES3bV+7YBFuBclkvq2n2HBHQ5azaBrK2lY=
X-Endpoint-Received: by B4 Relay for shyckless@gmail.com/default with auth_id=1498
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Suyuan Wang <stevewong@hust.edu.cn>

ptn5150_i2c_probe() gets the Type-C orientation switch first and the
USB role switch after it. Both are released by
ptn5150_work_sync_and_put(), but that devm action is only added after
both lookups:

	info->orient_sw = fwnode_typec_switch_get(connector);
	...
	info->role_sw = usb_role_switch_get(info->dev);
	...
	if (IS_ERR(info->role_sw))
		return dev_err_probe(...);

	ret = devm_add_action_or_reset(dev, ptn5150_work_sync_and_put, info);

If the role switch lookup fails, the reference to the orientation switch
(device and module references) is never dropped. If the orientation
switch is available but the role switch is not registered yet, the role
switch lookup returns -EPROBE_DEFER, and each retry can leak another
orientation switch reference.

Put the orientation switch on this error path.

Backporting this fix requires commit c5cc8c44b7ae ("extcon: ptn5150:
Avoid IRQ vs probe race and drop mutex"), or equivalent IRQ ordering,
so that no IRQ work can use the orientation switch on this error path.

Found with a static analysis tool and checked by hand.

Fixes: 842546c56345 ("extcon: ptn5150: Add Type-C orientation switch support")
Cc: stable@vger.kernel.org # needs the IRQ ordering commit named above
Co-developed-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Suyuan Wang <stevewong@hust.edu.cn>
---
Based on extcon-next, where the IRQ is requested after the switch
lookups and the cleanup action, so no IRQ work can use the orientation
switch on this error path.

Compile tested on x86_64 (W=1, no new warnings). I don't have the
hardware.
---
 drivers/extcon/extcon-ptn5150.c | 4 +++-
 1 file changed, 3 insertions(+), 1 deletion(-)

diff --git a/drivers/extcon/extcon-ptn5150.c b/drivers/extcon/extcon-ptn5150.c
index ef8daebd7bb8..5958cedf5b88 100644
--- a/drivers/extcon/extcon-ptn5150.c
+++ b/drivers/extcon/extcon-ptn5150.c
@@ -331,9 +331,11 @@ static int ptn5150_i2c_probe(struct i2c_client *i2c)
 	info->role_sw = usb_role_switch_get(info->dev);
 	if (!info->role_sw && connector)
 		info->role_sw = fwnode_usb_role_switch_get(connector);
-	if (IS_ERR(info->role_sw))
+	if (IS_ERR(info->role_sw)) {
+		typec_switch_put(info->orient_sw);
 		return dev_err_probe(info->dev, PTR_ERR(info->role_sw),
 				     "failed to get role switch\n");
+	}
 
 	ret = devm_add_action_or_reset(dev, ptn5150_work_sync_and_put, info);
 	if (ret)



