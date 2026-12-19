From: Peder Bergan <peder.bergan@gmail.com>
Date: Sat, 19 Dec 2026 09:29:51 +0100
Subject: [PATCH] cpufreq: rcpufreq_dt: Use static property names for supply
 lookup
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261219-perf-rcpufreq-static-supply-v1-1-99d375ddec04@gmail.com>
X-B4-Tracking: v=1; b=H4sIAH5AJmsC/0XMQQrCMBCF4auUWTtoorboVcRFMk5sRGqcaUQpv
 btJXbj8H49vAmWJrHBsJhB+RY2PoYRZNUC9G66M8VIa7Ma2xpoDJpaAQikH4Sfq6MZIqDml+wf
 bzjtD3XYfaAdFSMIhvhf9dP61Zn9jGitZH94poxc3UF+nmus/vqgwz19iIAI1pgAAAA==
X-Change-ID: 20261219-perf-rcpufreq-static-supply-67ba1c735fc4
To: "Rafael J. Wysocki" <rafael@kernel.org>, 
 Viresh Kumar <viresh.kumar@linaro.org>
Cc: linux-pm@vger.kernel.org, rust-for-linux@vger.kernel.org, 
 linux-kernel@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797668999; l=2394;
 i=peder.bergan@gmail.com; s=kernel-contributions; h=from:subject:message-id;
 bh=+tTMP7hPDp1UwAj31zKvYVK+Rlxfvd8GgAoIPqDjsEU=;
 b=qtzpWxH2JdBU6EN6Kl33NZ0gFjx2VAXXA3aIPZPVua8lKiOYp4xNkVfZfycFgDnJziO1Z0dR8
 aAKGicVYBnNDFADqfBbpjdAWfY9u395HnutHcFKpNPAXDkE+IDjpxI5
X-Developer-Key: i=peder.bergan@gmail.com; a=ed25519;
 pk=39790pn1YZCulHBoUG1uiQI1Hm01EvhBEa2zVrS/yN0=
X-Endpoint-Received: by B4 Relay for peder.bergan@gmail.com/kernel-contributions with auth_id=1395
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The driver only looks for "cpu0-supply" and "cpu-supply". Formatting
each property name into a CString requires a temporary allocation
even when the property is absent. CPU0 can try both names during
policy initialization.

Pass C string literals directly to property_present() and copy the
matching supply name into the CString required by the OPP API.
Keep the copy inside each lookup so that a failed "cpu0" allocation
still falls back to "cpu".

This saves one temporary allocation per property checked, up to two
during CPU0 policy initialization. Copying the matching name also
avoids formatting it and scanning it for embedded NUL bytes.

Signed-off-by: Peder Bergan <peder.bergan@gmail.com>
---
OpenAI Codex assisted with coding and testing.
---
 drivers/cpufreq/rcpufreq_dt.rs | 22 +++++++++++-----------
 1 file changed, 11 insertions(+), 11 deletions(-)

diff --git a/drivers/cpufreq/rcpufreq_dt.rs b/drivers/cpufreq/rcpufreq_dt.rs
index 656bc960f5418f..7a0df179cefcd8 100644
--- a/drivers/cpufreq/rcpufreq_dt.rs
+++ b/drivers/cpufreq/rcpufreq_dt.rs
@@ -22,22 +22,22 @@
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
-
 /// Finds supply name for the CPU from DT.
 fn find_supply_names(dev: &Device, cpu: cpu::CpuId) -> Option<KVec<CString>> {
+    let node = dev.fwnode()?;
+    let find = |prop: &CStr, name: &CStr| {
+        if node.property_present(prop) {
+            CString::try_from(name).ok()
+        } else {
+            None
+        }
+    };
+
     // Try "cpu0" for older DTs, fallback to "cpu".
     (cpu.as_u32() == 0)
-        .then(|| find_supply_name_exact(dev, "cpu0"))
+        .then(|| find(c"cpu0-supply", c"cpu0"))
         .flatten()
-        .or_else(|| find_supply_name_exact(dev, "cpu"))
+        .or_else(|| find(c"cpu-supply", c"cpu"))
         .and_then(|name| kernel::kvec![name].ok())
 }
 

---
base-commit: 579ff0cb0937741c6cc2202f0bd5372ec4389865
change-id: 20261219-perf-rcpufreq-static-supply-67ba1c735fc4

Best regards,
--  
Peder Bergan <peder.bergan@gmail.com>

