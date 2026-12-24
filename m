From: Ruiqi Liu <Pnut@vip.qq.com>
Date: Fri, 25 Dec 2026 05:02:22 +0800
Subject: [PATCH] regulator: core: Fix suspend_*_state sysfs output
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261225-b4-regulator-suspend-state-show-v1-1-36791028a08f@vip.qq.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/yWNQQ7CMAwEv1L5jCUSoAS+gjjEjWmDIKnsBJCq/
 p0WjjNazU6gLJEVzs0Ewq+oMacFzKaBbvCpZ4xhYbBb2xprD0h7FO7rw5csqFVHTgG1+MKoQ36
 jc+bodqElohMslVH4Fj+/h8v1z1rpzl1Zs+uCvDKS+NQNq3p6LSwwz18RxqFGnAAAAA==
X-Change-ID: 20261225-b4-regulator-suspend-state-show-881783d6bbb9
To: Liam Girdwood <lgirdwood@gmail.com>, Mark Brown <broonie@kernel.org>
Cc: Marek Szyprowski <m.szyprowski@samsung.com>, 
 linux-kernel@vger.kernel.org, stable@vger.kernel.org, 
 Ruiqi Liu <Pnut@vip.qq.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798146142; l=5251;
 i=Pnut@vip.qq.com; s=20261224; h=from:subject:message-id;
 bh=zKcBsYcybHsJv03ha8hrA6ucfScN87merqeBGHcHXVw=;
 b=UzbB3TIcIjlKjzkomBiuAvo3zstFvjWwoVPRE+8xl/dvZ3gk/SKPhgUSNCc5rGu/CSmyZWWQ0
 ffFyVXluWDnAQaCD1nTmVjCSS0OCfJbKHHdRxbNSvC+3mYWa7ZXLbRE
X-Developer-Key: i=Pnut@vip.qq.com; a=ed25519;
 pk=CdIoF9l3A1vHgPJXQ58zcWntxB44bGqWSczMOfSm8Xk=
X-Endpoint-Received: by B4 Relay for Pnut@vip.qq.com/20261224 with auth_id=1990
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Commit 72069f9957a1 ("regulator: leave one item to record whether
regulator is enabled") encoded struct regulator_state.enabled as
DO_NOTHING_IN_SUSPEND (-1), DISABLE_IN_SUSPEND (0), and
ENABLE_IN_SUSPEND (1), matching regulator_print_state() (>0 for
"enabled", 0 for "disabled", <0 for "unknown").

Commit 3edd79cf5a44 ("regulator: Fix 'do-nothing' value for regulators
without suspend state") shifted these values to
DO_NOTHING_IN_SUSPEND (0), DISABLE_IN_SUSPEND (1), and
ENABLE_IN_SUSPEND (2) so zero-initialized constraints default to doing
nothing, but missed updating suspend_mem_state_show(),
suspend_disk_state_show(), and suspend_standby_state_show(). As a
result, all three sysfs attributes report "enabled" for
DISABLE_IN_SUSPEND and "disabled" for DO_NOTHING_IN_SUSPEND instead of
the "enabled", "disabled", and "unknown" strings documented in
Documentation/ABI/testing/sysfs-class-regulator.

Add a dedicated regulator_print_suspend_state() helper that decodes
ENABLE_IN_SUSPEND, DISABLE_IN_SUSPEND, and DO_NOTHING_IN_SUSPEND
explicitly, leaving regulator_print_state() unchanged for state_show().

Fixes: 3edd79cf5a44 ("regulator: Fix 'do-nothing' value for regulators without suspend state")
Cc: stable@vger.kernel.org
Signed-off-by: Ruiqi Liu <Pnut@vip.qq.com>
---
Testing (Cool Pi CM5 GenBook RK3588, 7.3.10-edge-reg23 carrying this
patch and the orthogonal RK806 LDO is_enabled fix, 2 boots:
initial boot + warm reboot):
- Static / compile:
  * make ARCH=arm64 W=1 drivers/regulator/core.o: 0 warnings; verified
    arm64 disassembly of suspend_{mem,disk,standby}_state_show() and
    unchanged state_show().
  * scripts/checkpatch.pl --strict: 0 errors, 0 warnings, 0 checks.
- RED (unpatched 7.3.10-edge, stock DTB, 36 regulators):
  * 18/18 regulator-off-in-suspend rails report
    suspend_mem_state=enabled (inverted).
  * 6/6 regulator-on-in-suspend rails report suspend_mem_state=enabled.
  * 12/12 rails without regulator-state-mem report
    suspend_mem_state=disabled (wrong).
  * 36/36 rails without regulator-state-{disk,standby} report
    suspend_disk_state=disabled and suspend_standby_state=disabled.
- GREEN (patched 7.3.10-edge-reg23, Boot 1 + Warm Reboot 2, 36/36):
  * 18/18 regulator-off-in-suspend rails flip
    suspend_mem_state: enabled -> disabled.
  * 6/6 regulator-on-in-suspend rails remain suspend_mem_state=enabled.
  * 12/12 rails without regulator-state-mem flip
    suspend_mem_state: disabled -> unknown.
  * 36/36 rails without regulator-state-{disk,standby} flip both
    suspend_disk_state and suspend_standby_state: disabled -> unknown.
  * 100% 1-to-1 match against rk3588-coolpi-cm5.dtsi +
    rk3588-coolpi-cm5-genbook.dts; state_show() unaffected; 0 failed
    units, 0 Oops/BUG/SError across both boots.

Tool-assisted development disclosure (per
Documentation/process/generated-content.rst):
- Root-cause audit, patch authoring, static/compile validation, and
  live RK3588 hardware-in-the-loop verification: Antigravity CLI
  (Gemini Neon).
- Independent adversarial ABI, code, and raw HIL log audit:
  Antigravity CLI (Gemini Carbon, High).
---
 drivers/regulator/core.c | 25 +++++++++++++++++++------
 1 file changed, 19 insertions(+), 6 deletions(-)

diff --git a/drivers/regulator/core.c b/drivers/regulator/core.c
index 14422cfe8..0d998cad2 100644
--- a/drivers/regulator/core.c
+++ b/drivers/regulator/core.c
@@ -885,13 +885,26 @@ static ssize_t suspend_standby_mode_show(struct device *dev,
 }
 static DEVICE_ATTR_RO(suspend_standby_mode);
 
+static ssize_t regulator_print_suspend_state(char *buf, int state)
+{
+	switch (state) {
+	case ENABLE_IN_SUSPEND:
+		return sysfs_emit(buf, "enabled\n");
+	case DISABLE_IN_SUSPEND:
+		return sysfs_emit(buf, "disabled\n");
+	case DO_NOTHING_IN_SUSPEND:
+	default:
+		return sysfs_emit(buf, "unknown\n");
+	}
+}
+
 static ssize_t suspend_mem_state_show(struct device *dev,
 				      struct device_attribute *attr, char *buf)
 {
 	struct regulator_dev *rdev = dev_get_drvdata(dev);
 
-	return regulator_print_state(buf,
-			rdev->constraints->state_mem.enabled);
+	return regulator_print_suspend_state(buf,
+					     rdev->constraints->state_mem.enabled);
 }
 static DEVICE_ATTR_RO(suspend_mem_state);
 
@@ -900,8 +913,8 @@ static ssize_t suspend_disk_state_show(struct device *dev,
 {
 	struct regulator_dev *rdev = dev_get_drvdata(dev);
 
-	return regulator_print_state(buf,
-			rdev->constraints->state_disk.enabled);
+	return regulator_print_suspend_state(buf,
+					     rdev->constraints->state_disk.enabled);
 }
 static DEVICE_ATTR_RO(suspend_disk_state);
 
@@ -910,8 +923,8 @@ static ssize_t suspend_standby_state_show(struct device *dev,
 {
 	struct regulator_dev *rdev = dev_get_drvdata(dev);
 
-	return regulator_print_state(buf,
-			rdev->constraints->state_standby.enabled);
+	return regulator_print_suspend_state(buf,
+					     rdev->constraints->state_standby.enabled);
 }
 static DEVICE_ATTR_RO(suspend_standby_state);
 

---
base-commit: f0457033b41dc8e59db6532666f1f9024c1b4418
change-id: 20261225-b4-regulator-suspend-state-show-881783d6bbb9

Best regards,
--  
Ruiqi Liu <Pnut@vip.qq.com>

