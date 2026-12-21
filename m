From: Peder Bergan <peder.bergan@gmail.com>
Date: Mon, 21 Dec 2026 08:41:07 +0100
Subject: [PATCH v2] cpufreq: rcpufreq_dt: Propagate supply allocation
 failures
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-perf-rcpufreq-static-supply-v2-1-7af1cc2ae89c@gmail.com>
X-B4-Tracking: v=1; b=H4sIABLYKGsC/43Oyw6CMBCF4VcxXTtKyy248j0Mi3Y6QA2X2gKRE
 N5digu3Lv/J5MtZmSdnyLPbaWWOZuPN0O8hzieGjexrAqP3ZiISGRe8AEuuAod2qhy9wI9yNAh
 +srZdIMuV5JjHaYUJ2wXrqDLvQ3+U3/aTehKOgQwfSnoC5WSPTTiFvP7wQw1vjfHj4JZj5cwD9
 9+gmQOHotBxnmpNGCX3upOmveDQsXLbtg+r2Nrf/wAAAA==
X-Change-ID: 20261219-perf-rcpufreq-static-supply-67ba1c735fc4
To: "Rafael J. Wysocki" <rafael@kernel.org>, 
 Viresh Kumar <viresh.kumar@linaro.org>
Cc: Zhongqiu Han <zhongqiu.han@oss.qualcomm.com>, linux-pm@vger.kernel.org, 
 rust-for-linux@vger.kernel.org, linux-kernel@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797838875; l=3508;
 i=peder.bergan@gmail.com; s=kernel-contributions; h=from:subject:message-id;
 bh=8Eq//KzlrJwjcxuaNJGyrtaHG+6lupomsf9BeLjzj3k=;
 b=NasrEl750aigh5HTflA0vRcyUAcQJXa4sFHMqQ0BFhC4c04DKeQ2NHoADn4FRajlQxBUnu9AT
 cWFgsp2FQeNAMcKvGUPrVmEyrWVQvYLkYtwMnjs3/kxMyqD3quftUG9
X-Developer-Key: i=peder.bergan@gmail.com; a=ed25519;
 pk=39790pn1YZCulHBoUG1uiQI1Hm01EvhBEa2zVrS/yN0=
X-Endpoint-Received: by B4 Relay for peder.bergan@gmail.com/kernel-contributions with auth_id=1395
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

find_supply_names() returns None both when the device tree has no
supply property and when an allocation fails. As a result, init()
can skip regulator configuration even when a supply is present.
On CPU0, an allocation failure can also cause the driver to fall
back to "cpu" despite the presence of "cpu0-supply".

Look up the supply using static property names and return a borrowed
name, as cpufreq-dt does. Prefer "cpu0-supply" on CPU0 and only try
"cpu-supply" there if the legacy property is absent.

Allocate the CString and its vector in init() so that either failure
returns -ENOMEM. This also avoids allocating temporary property names.

Fixes: 06149d8f2216 ("cpufreq: Add Rust-based cpufreq-dt driver")
Reported-by: Zhongqiu Han <zhongqiu.han@oss.qualcomm.com>
Closes: https://lore.kernel.org/r/ae31bf4e-72a2-4503-a444-0b6152c75c9d@oss.qualcomm.com
Signed-off-by: Peder Bergan <peder.bergan@gmail.com>
---
OpenAI Codex assisted with coding and testing.
---
Changes in v2:
- Select the supply without allocating, as suggested by Zhongqiu Han.
- Return -ENOMEM from init() if allocating the name or vector fails.
- Add Fixes, Reported-by and Closes tags.
- Link to v1: https://patch.msgid.link/20261219-perf-rcpufreq-static-supply-v1-1-99d375ddec04@gmail.com
---
 drivers/cpufreq/rcpufreq_dt.rs | 31 +++++++++++++------------------
 1 file changed, 13 insertions(+), 18 deletions(-)

diff --git a/drivers/cpufreq/rcpufreq_dt.rs b/drivers/cpufreq/rcpufreq_dt.rs
index 656bc960f5418f..e18c176f60bb13 100644
--- a/drivers/cpufreq/rcpufreq_dt.rs
+++ b/drivers/cpufreq/rcpufreq_dt.rs
@@ -22,23 +22,16 @@
     sync::Arc,
 };
 
-/// Finds exact supply name from the OF node.
-fn find_supply_name_exact(dev: &Device, name: &str) -> Option<CString> {
-    let prop_name = CString::try_from_fmt(fmt!("{name}-supply")).ok()?;
-    dev.fwnode()?
-        .property_present(&prop_name)
-        .then(|| CString::try_from_fmt(fmt!("{name}")).ok())
-        .flatten()
-}
+/// Finds the CPU supply name in the device tree.
+fn find_supply_name(dev: &Device, cpu: cpu::CpuId) -> Option<&'static CStr> {
+    let node = dev.fwnode()?;
 
-/// Finds supply name for the CPU from DT.
-fn find_supply_names(dev: &Device, cpu: cpu::CpuId) -> Option<KVec<CString>> {
-    // Try "cpu0" for older DTs, fallback to "cpu".
-    (cpu.as_u32() == 0)
-        .then(|| find_supply_name_exact(dev, "cpu0"))
-        .flatten()
-        .or_else(|| find_supply_name_exact(dev, "cpu"))
-        .and_then(|name| kernel::kvec![name].ok())
+    // Older device trees use "cpu0-supply" for CPU0.
+    if cpu.as_u32() == 0 && node.property_present(c"cpu0-supply") {
+        return Some(c"cpu0");
+    }
+
+    node.property_present(c"cpu-supply").then_some(c"cpu")
 }
 
 /// Represents the cpufreq dt device.
@@ -75,8 +68,10 @@ fn init(policy: &mut cpufreq::Policy) -> Result<Self::PData> {
 
         mask.set(cpu);
 
-        let token = find_supply_names(dev, cpu)
-            .map(|names| {
+        let token = find_supply_name(dev, cpu)
+            .map(|name| {
+                let names = kernel::kvec![CString::try_from(name)?]?;
+
                 opp::Config::<Self>::new()
                     .set_regulator_names(names)?
                     .set(dev)

---
base-commit: 579ff0cb0937741c6cc2202f0bd5372ec4389865
change-id: 20261219-perf-rcpufreq-static-supply-67ba1c735fc4

Best regards,
--  
Peder Bergan <peder.bergan@gmail.com>

