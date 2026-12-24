From: Ruiqi Liu <Pnut@vip.qq.com>
Date: Fri, 25 Dec 2026 05:02:15 +0800
Subject: [PATCH] regulator: of: Use node parameter in of_get_regulator()
 fallback
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261225-b4-regulator-of-get-node-v1-1-60bbd92f572d@vip.qq.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/yWMQQ7CMAwEv1L5jKXUKT3wFcQhSd02CBJkpwip6
 t9J4DirndlBWSIrXLodhN9RY04V+lMHYXVpYYxTZSBDY090Rj+g8LI9XMmCecaFC6Y8MY5k2Zr
 BULAOqv4SnuPnl77e/qybv3Mordce3imjF5fC2qan08ICx/EFMNO3d5UAAAA=
X-Change-ID: 20261225-b4-regulator-of-get-node-623e30402c3a
To: Liam Girdwood <lgirdwood@gmail.com>, Mark Brown <broonie@kernel.org>
Cc: Chen-Yu Tsai <wenst@chromium.org>, 
 Sebastian Reichel <sebastian.reichel@collabora.com>, 
 Heiko Stuebner <heiko@sntech.de>, linux-kernel@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, linux-rockchip@lists.infradead.org, 
 stable@vger.kernel.org, Ruiqi Liu <Pnut@vip.qq.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798146135; l=5206;
 i=Pnut@vip.qq.com; s=20261224; h=from:subject:message-id;
 bh=K8jjLAH954LGJfBJVJu3FRHwPzz3cGB9jN0rKicVkqM=;
 b=pc5xC7BNJ8ZklBdDeorKmFo9k64OyxQNTQlj/G7RBn3n2kTG+iRrPEqHXfnnHwKELutChEJQc
 t/Xmw/Twn6LDlkgC/uJlla86ZOkQ4CVE4i9zF+D8wTQP3FWBsvkLwlO
X-Developer-Key: i=Pnut@vip.qq.com; a=ed25519;
 pk=CdIoF9l3A1vHgPJXQ58zcWntxB44bGqWSczMOfSm8Xk=
X-Endpoint-Received: by B4 Relay for Pnut@vip.qq.com/20261224 with auth_id=1990
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Commit 5441b6975adc ("regulator: Add of_regulator_get_optional() for
pure DT regulator lookup") added a separate device_node parameter to
of_get_regulator() and updated the initial dev_dbg() and
of_parse_phandle() calls to use @node instead of dev->of_node, but
missed the fallback of_get_child_regulator() call and the failure
dev_dbg() message.

When callers such as devm_of_regulator_get() or
of_regulator_get_optional() pass a child device_node that does not have
the requested "<supply>-supply" property, of_get_child_regulator()
walks all children of dev->of_node instead of @node and silently
returns the first sibling's supply. For example, on RK3588
rockchip-pm-domain, power-domain@13 (pd_vcodec) omits domain-supply
and instead of falling back to the dummy regulator, silently binds to
a sibling domain's supply (vdd_gpu_s0 on power-domain@12, or
vdd_npu_s0 on power-domain@8 when enabled), causing VPU decode to
toggle the GPU or NPU buck regulator.

Passing dev == NULL, which is permitted since @dev is only used for
dev_printk() messages, also triggers a NULL pointer dereference on
dev->of_node if the direct property lookup misses.

Use @node in both of_get_child_regulator() and the failure dev_dbg()
message.

Fixes: 5441b6975adc ("regulator: Add of_regulator_get_optional() for pure DT regulator lookup")
Cc: stable@vger.kernel.org
Signed-off-by: Ruiqi Liu <Pnut@vip.qq.com>
---
Testing (Cool Pi CM5 GenBook RK3588, 7.3.10-edge + this patch, with
of_regulator.dyndbg=+p):
- Static / compile:
  * make ARCH=arm64 W=1 drivers/regulator/of_regulator.o: 0 warnings.
  * scripts/checkpatch.pl --strict: 0 errors, 0 warnings, 0 checks.
- RED (unpatched 7.3.10-edge, stock DTB):
  * vdd_gpu_s0 open_count=3 (mali + pd_gpu + hijacking pd_vcodec);
    regulator-dummy has no power-controller-domain consumer.
  * H.264/H.265/VP9 hardware decode (rkvdec0 -> pd_vcodec) increments
    vdd_gpu_s0 num_users 1 -> 2 -> 1.
- RED (unpatched 7.3.10-edge, DTB with &pd_npu domain-supply and
  vdd_npu_s0 minus regulator-always-on, rocket unloaded so vdd_npu_s0
  is disabled/users=0):
  * pd_vcodec migrates to vdd_npu_s0 (open_count=2 with rocket
    unloaded, 3 with rocket loaded); every H.264/H.265/VP9 decode
    toggles vdd_npu_s0 disabled(0) -> enabled(1) -> disabled(0).
- GREEN (patched 7.3.10-edge-regfix, stock DTB):
  * dmesg captures:
      rockchip-pm-domain fd8d8000.power-management:power-controller:
        Looking up domain-supply property in node
        /power-management@fd8d8000/power-controller/power-domain@13
        failed
      rockchip-pm-domain fd8d8000.power-management:power-controller:
        supply domain not found, using dummy regulator
  * vdd_gpu_s0 open_count drops 3 -> 2; regulator-dummy gains
    power-controller-domain (open_count 7 -> 8).
  * 6-codec VPU hardware decode (H.264/H.265/VP9/AV1/VP8/MPEG-2,
    60/60 bit-exact frames each, 0 dmesg errors): vdd_gpu_s0 stays
    enabled(675000uV,users=1) strictly throughout while regulator-dummy
    transitions 8 -> 9 -> 8 on H.264/H.265/VP9.
- GREEN (patched 7.3.10-edge-regfix, rebuilt DTB with &pd_npu enabled
  and vdd_npu_s0 minus regulator-always-on):
  * vdd_npu_s0 open_count drops 3 -> 2 (with rocket loaded) and 2 -> 1
    (with rocket unloaded, state=disabled, num_users=0).
  * Rocket 3-core runtime PM, 200-1000 MHz / 700-850 mV DVFS, DRM BO
    IOCTLs, and Mesa Teflon delegate load all pass.
  * With rocket unloaded (vdd_npu_s0=disabled, users=0), all 6 VPU
    decoders decode 60/60 bit-exact frames with 0 dmesg errors while
    vdd_npu_s0 remains disabled(700000uV,users=0) and vdd_gpu_s0
    remains enabled(675000uV,users=1) before, during, and after every
    decode (regulator-dummy transitions 8 -> 9 -> 8 on H.264/H.265/VP9).
  * modprobe rocket cleanly restores all 3 cores and /dev/accel/accel0.

Tool-assisted development disclosure (per
Documentation/process/generated-content.rst):
- Root-cause discovery during RK3588 hardware testing, patch authoring,
  and live hardware-in-the-loop verification: Antigravity CLI (Gemini
  Neon).
- Independent adversarial caller, code, and raw HIL log audit:
  Antigravity CLI (Gemini Carbon, High).
---
 drivers/regulator/of_regulator.c | 4 ++--
 1 file changed, 2 insertions(+), 2 deletions(-)

diff --git a/drivers/regulator/of_regulator.c b/drivers/regulator/of_regulator.c
index 81d4f8b64..f009c9bdd 100644
--- a/drivers/regulator/of_regulator.c
+++ b/drivers/regulator/of_regulator.c
@@ -625,11 +625,11 @@ static struct device_node *of_get_regulator(struct device *dev, struct device_no
 	if (regnode)
 		return regnode;
 
-	regnode = of_get_child_regulator(dev->of_node, prop_name);
+	regnode = of_get_child_regulator(node, prop_name);
 	if (regnode)
 		return regnode;
 
-	dev_dbg(dev, "Looking up %s property in node %pOF failed\n", prop_name, dev->of_node);
+	dev_dbg(dev, "Looking up %s property in node %pOF failed\n", prop_name, node);
 	return NULL;
 }
 

---
base-commit: f0457033b41dc8e59db6532666f1f9024c1b4418
change-id: 20261225-b4-regulator-of-get-node-623e30402c3a

Best regards,
--  
Ruiqi Liu <Pnut@vip.qq.com>

