From: Juha Jeon <jjuha@vt.edu>
Date: Tue, 22 Dec 2026 12:28:24 +0000
Subject: [PATCH v2] rust: opp: hold the required device in ConfigToken to
 fix a use-after-free
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261222-opp-required-dev-v2-1-87a7b33583d4@vt.edu>
X-B4-Tracking: v=1; b=H4sIAOdsKmsC/32Nyw6CMBBFf4XM2jFtDU1x5X8YFkAHGReAfUVD+
 u9S3Ls8ybnnbuDJMXm4Vhs4Sux5mXdQpwqGqZsfhGx3BiWUlkrWuKwrOnpFdmTRUkLT0SAa25h
 ajLDPVkcjv4/kvf2xj/2ThlA6xZjYh8V9js8ki/cnnyRK7GphjRSm1/pyS+FMNkKbc/4CPFnnS
 L8AAAA=
X-Change-ID: 20261215-opp-required-dev-8aec09d9850f
To: Viresh Kumar <vireshk@kernel.org>, Nishanth Menon <nm@ti.com>, 
 Stephen Boyd <sboyd@kernel.org>
Cc: Miguel Ojeda <ojeda@kernel.org>, Boqun Feng <boqun@kernel.org>, 
 Gary Guo <gary@garyguo.net>, 
 =?utf-8?q?Bj=C3=B6rn_Roy_Baron?= <bjorn3_gh@protonmail.com>, 
 Benno Lossin <lossin@kernel.org>, Andreas Hindborg <a.hindborg@kernel.org>, 
 Alice Ryhl <aliceryhl@google.com>, Trevor Gross <tmgross@umich.edu>, 
 Danilo Krummrich <dakr@kernel.org>, 
 Daniel Almeida <daniel.almeida@collabora.com>, 
 Tamir Duberstein <tamird@kernel.org>, 
 Alexandre Courbot <acourbot@nvidia.com>, 
 =?utf-8?q?Onur_=C3=96zkan?= <work@onurozkan.dev>, linux-pm@vger.kernel.org, 
 rust-for-linux@vger.kernel.org, stable@vger.kernel.org, 
 Zhongqiu Han <zhongqiu.han@oss.qualcomm.com>, Juha Jeon <jjuha@vt.edu>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797942522; l=6373;
 i=jjuha@vt.edu; s=mir6; h=from:subject:message-id;
 bh=Zun64/XS4fHlUixuxFjz76w+OlTMePgxDWa1i7N78Do=;
 b=65Q0RlyKVEXBnaYlrQB71d1CspOjiBoEE9LB2YBDWit+ftdoDukm94GVxKp4oXy2ibZRRL7D6
 qmpmGTQqbTCAW/KxxVScQUxzQdbiD5gRFzjlxbj8L8Gtj79MpzDloAG
X-Developer-Key: i=jjuha@vt.edu; a=ed25519;
 pk=+Su1nHA9TVNSDwJn1gukeF/8lCMOto+hEOEZR8XHrvU=
X-Endpoint-Received: by B4 Relay for jjuha@vt.edu/mir6 with auth_id=1882
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Config::set() passes the raw pointer of the device stored by
Config::set_required_dev() to dev_pm_opp_set_config() and then drops
the Config, and with it the ARef it holds to that device. The OPP core
takes no reference either: _opp_set_required_dev() stores the pointer
in opp_table->required_devs[], and _set_required_opps() uses it on
every OPP change until the configuration is cleared. If the required
device is freed before that, the next OPP change reads freed memory.
Safe Rust code can get there. So, the abstraction is unsound and the
SAFETY comment on the dev_pm_opp_set_config() call is wrong for the
required device.

Keep a clone of the ARef in ConfigToken. Fields are dropped after
Drop::drop() returns, so the reference is released after
dev_pm_opp_clear_config(). Update the SAFETY comment to match.

No in-tree driver calls set_required_dev() today. In a test, a module
with no unsafe code calls set_opp() after the required device has been
removed. On v7.4-rc5 (arm64 QEMU virt, KASAN), every iteration gave
this report:

  BUG: KASAN: slab-use-after-free in dev_pm_domain_set_performance_state+0x3c/0x8c
  Read of size 8
  Call trace:
   dev_pm_domain_set_performance_state
   _set_opp
   dev_pm_opp_set_opp

With this change, none did.

Fixes: ce32e2d47ce6 ("rust: opp: Add abstractions for the configuration options")
Cc: stable@vger.kernel.org
Reviewed-by: Zhongqiu Han <zhongqiu.han@oss.qualcomm.com>
Signed-off-by: Juha Jeon <jjuha@vt.edu>
---
The fix could instead go in the OPP core with get_device() in
_opp_set_required_dev() and put_device() in _opp_put_required_dev().
That would cover every user of required_dev, but the C users today
(genpd and dev_pm_domain_attach_list()) clear the configuration before
the required device goes away, so they do not need it. I can send the
C version instead if you prefer it.

With either fix the removed device stays allocated until the
configuration is cleared. genpd has taken it off the domain and set its
pm_domain to NULL by then, so later OPP changes skip it.

ConfigToken does not hold the device passed to set() either. The OPP
core keeps bare pointers to it in four places. The clocks named in the
configuration and the table's own clock keep a pointer to its name,
which clk_summary in debugfs prints. The table's interconnect paths
keep the device, and interconnect_summary and the icc_set_bw
tracepoints read its name. The tracepoints also read it when the paths
are put as the table is freed, which can happen inside
dev_pm_opp_clear_config(). The table's device list keeps the device
until the table is freed, and debugfs reads it there when a table
shared by several devices is released. So, a ConfigToken kept after its
device is freed can lead to reads of freed memory, but only through
debugfs or tracing. None of these is reproduced. C callers have the
same rule. Holding a reference to the device in ConfigToken the same
way as the required device would cover the usual case where only one
device uses the table. I can send that as a separate patch.

Tested on v7.4-rc5 (arm64 QEMU virt, KASAN) with a test module that has
no unsafe code and test-only scaffolding, a genpd provider without
hardware and a bus whose unbind removes the required device. The
control keeps its own reference to the required device. Each case ran
15 times, 2000 iterations per run. Iterations with a KASAN report, the
same in every run:

    v7.4-rc5               test      2000
    v7.4-rc5               control      0
    v7.4-rc5 + this patch  test         0
    v7.4-rc5 + this patch  control      0

rust/kernel/opp.rs and drivers/opp/core.c are the same in v7.4-rc7. The
patch builds on v7.4-rc7 and applies to next-20261211. The test module
is at https://github.com/jjuha0/rust-opp-required-dev-test/tree/v1.
---
Changes in v2:
- Add Cc: stable (Andreas Hindborg)
- Reword the SAFETY comment as Andreas Hindborg suggested
- Add Reviewed-by from Zhongqiu Han
- Link to v1: https://patch.msgid.link/20261215-opp-required-dev-v1-1-a50d8108b663@vt.edu
---
 rust/kernel/opp.rs | 17 +++++++++++++----
 1 file changed, 13 insertions(+), 4 deletions(-)

diff --git a/rust/kernel/opp.rs b/rust/kernel/opp.rs
index 62e44676125d..c18af86e6be2 100644
--- a/rust/kernel/opp.rs
+++ b/rust/kernel/opp.rs
@@ -314,12 +314,17 @@ fn config_regulators(
 ///
 /// Returned by the OPP core when configuration is applied to a [`Device`]. The associated
 /// configuration is automatically cleared when the token is dropped.
-pub struct ConfigToken(i32);
+pub struct ConfigToken {
+    token: i32,
+    // The OPP core keeps the required device's pointer until the configuration is cleared, and
+    // takes no reference to it. Keep one here; it is dropped after `dev_pm_opp_clear_config`.
+    _required_dev: Option<ARef<Device>>,
+}
 
 impl Drop for ConfigToken {
     fn drop(&mut self) {
         // SAFETY: This is the same token value returned by the C code via `dev_pm_opp_set_config`.
-        unsafe { bindings::dev_pm_opp_clear_config(self.0) };
+        unsafe { bindings::dev_pm_opp_clear_config(self.token) };
     }
 }
 
@@ -492,10 +497,14 @@ pub fn set(self, dev: &Device) -> Result<ConfigToken> {
 
             // SAFETY: The requirements are satisfied by the existence of [`Device`] and its safety
             // requirements. The OPP core guarantees not to access fields of [`Config`] after this
-            // call and so we don't need to save a copy of them for future use.
+            // call, except the required device, which it uses until the configuration is cleared.
+            // The returned [`ConfigToken`] keeps a reference to the device until then.
             let ret = unsafe { bindings::dev_pm_opp_set_config(dev.as_raw(), &mut config) };
 
-            to_result(ret).map(|()| ConfigToken(ret))
+            to_result(ret).map(|()| ConfigToken {
+                token: ret,
+                _required_dev: self.required_dev.as_ref().map(|(req, _)| req.clone()),
+            })
         };
 
         // Ensure the closure does not accidentally drop owned data; if violated, the compiler

---
base-commit: 0c2bc7e77f8a46125d6da37a048612fe7dd4be24
change-id: 20261215-opp-required-dev-8aec09d9850f

Best regards,
--  
Juha Jeon <jjuha@vt.edu>

