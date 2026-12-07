From: Dave Airlie <airlied@redhat.com>
Date: Mon, 07 Dec 2026 10:56:19 +1000
Subject: [PATCH v5 3/3] nova-core: only bind to GPUs when explicitly
 requested
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261207-nova-nouveau-gsp-v5-3-44e7c28a72a5@redhat.com>
References: <20261207-nova-nouveau-gsp-v5-0-44e7c28a72a5@redhat.com>
In-Reply-To: <20261207-nova-nouveau-gsp-v5-0-44e7c28a72a5@redhat.com>
To: Lyude Paul <lyude@redhat.com>, Danilo Krummrich <dakr@kernel.org>, 
 Alexandre Courbot <acourbot@nvidia.com>
Cc: dri-devel@lists.freedesktop.org, nouveau@lists.freedesktop.org, 
 nova-gpu@lists.linux.dev, Dave Airlie <airlied@redhat.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=openpgp-sha256; l=3465; i=airlied@redhat.com;
 h=from:subject:message-id; bh=X0m++rZUsT0izqDHPFnWUhwSMPSz1hgLfehvsYhxDc4=;
 b=owEBbQKS/ZANAwAKAQx081l5xIa+AcsmYgBrFgQ7EThax9EQXqccyZOT1siakVBbpK6xkU17L
 soeF+n2l6WJAjMEAAEKAB0WIQQQptkdobBb0p9t66wMdPNZecSGvgUCaxYEOwAKCRAMdPNZecSG
 vr9SD/99Wl8YbLF9L2PxX6LlGWbq0Wy0lIG28X7DGo8SYJiO9AjCZqz1X08ClZX43jmc3Z/9Wf2
 /Nuh5AT1h2/B9zvHwK+JFSnzCyySWM2yWUp9XAiVcjPjDWHnHmqCwnHU0Oa4jz7BMOaZOjJNbTz
 WRqkn6ej9EH3mfzKVuWJJnhiZsAYwXmrdVpnQ/YvcF9IW1+dA7q3BOEtNGOR1LqMj8OswD15DUD
 C7/Sc6wOuIJiVC3GguzBmixhWR1Ev7jdvhHkPAClzmDQBbfVlsI3j/OFHWSXtGRBwN3Q++AgViT
 W7uzs02yjWZ/sFOfgwqcqsOAK51Lj404SVelGK5N8YVkda9Kxqp6IRei81nSLgQWvT3/yb5SMrB
 EkNJovSs7vN6yHxJaBm6AWmWzCMD7ttS4XvISJnZlpekMyWFdvAhmMej9AgvNDzYT/rqm/X05El
 I9QL08nrm8nCBmdcIMiBvp/8HDqoUyCKKjWtu2zV+QnGSGR0v10yX+5TlUmYUtUS9lqqdJ+bUD7
 szxQ0DsOn7j2EDaAdQAOjtWLohQmytxquxQBWGIY4LdkzM2NTC3NFJ072YT7zVt4TgKGZZpzKeH
 IFBwPEKazhGVtE3XWVDmezS2XJ+Vfvld0r5Daman3OtVh/e46CED6J+MJfcz046b4YfusCCXvLs
 VUlC0DBL76gcksQ==
X-Developer-Key: i=airlied@redhat.com; a=openpgp;
 fpr=10A6D91DA1B05BD29F6DEBAC0C74F35979C486BE
X-Endpoint-Received: by B4 Relay for airlied@redhat.com/default with auth_id=1321
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

nova-core currently binds to every NVIDIA GPU it supports
(GSP-capable, Turing and later GPUs), competing with nouveau for the
same devices.

Add a bind_gsp module parameter, defaulting to true unless nouveau is
built and configured to claim GSP-capable GPUs itself
(DRM_NOUVEAU_BIND_GSP, default Y). Unless binding is allowed, probe()
rejects the GPU with -ENODEV and leaves the device to other drivers,
such as nouveau. The PCI driver still registers, so module autoloading
via modalias keeps working when binding is disabled.

Configurations that do not build nouveau are unaffected: nova-core
binds automatically, as it is the only NVIDIA driver.

As nova-core is work in progress, the default (with nouveau built) is
to not bind at all. Developers can make nova-core the default NVIDIA
driver with nouveau's DRM_NOUVEAU_BIND_GSP=N, or boot with
nova-core.bind_gsp=1 on the kernel command line.

Signed-off-by: Dave Airlie <airlied@redhat.com>
---
 drivers/gpu/nova-core/driver.rs    |  4 ++++
 drivers/gpu/nova-core/nova_core.rs | 22 ++++++++++++++++++++++
 2 files changed, 26 insertions(+)

diff --git a/drivers/gpu/nova-core/driver.rs b/drivers/gpu/nova-core/driver.rs
index bea1b1b0844c..89f53944597c 100644
--- a/drivers/gpu/nova-core/driver.rs
+++ b/drivers/gpu/nova-core/driver.rs
@@ -106,6 +106,10 @@ fn probe<'bound>(
         dev_dbg!(pdev, "Probe Nova Core GPU driver.\n");
 
         try_pin_init!(NovaCore {
+            _: {
+                crate::NovaCoreModule::check_bind_allowed(pdev)?;
+            },
+
             _: {
                 pdev.enable_device_mem()?;
                 pdev.set_master();
diff --git a/drivers/gpu/nova-core/nova_core.rs b/drivers/gpu/nova-core/nova_core.rs
index 84f777844592..f5481112d49e 100644
--- a/drivers/gpu/nova-core/nova_core.rs
+++ b/drivers/gpu/nova-core/nova_core.rs
@@ -4,6 +4,7 @@
 
 use kernel::{
     device,
+    device::Core,
     driver::Registration,
     pci,
     prelude::*,
@@ -68,6 +69,23 @@ pub(crate) fn debugfs_data<'a>(_dev: &'a device::Device<device::Bound>) -> &'a D
     }
 }
 
+impl NovaCoreModule {
+    /// Check whether nova-core is allowed to bind to GPUs.
+    ///
+    /// Binding is allowed by default unless nouveau is built and configured
+    /// to claim GSP-capable GPUs itself (DRM_NOUVEAU_BIND_GSP, default Y);
+    /// the `bind_gsp` module parameter can override this in both directions.
+    /// Otherwise, NVIDIA GPUs are left to other drivers, such as nouveau.
+    pub(crate) fn check_bind_allowed(pdev: &pci::Device<Core<'_>>) -> Result {
+        if crate::module_parameters::bind_gsp.value() {
+            return Ok(());
+        }
+
+        dev_info!(pdev, "Not binding to GPU; (bind_gsp=0)\n");
+        Err(ENODEV)
+    }
+}
+
 impl InPlaceModule for NovaCoreModule {
     fn init(module: &'static kernel::ThisModule) -> impl PinInit<Self, Error> {
         try_pin_init!(Self {
@@ -97,6 +115,10 @@ fn init(module: &'static kernel::ThisModule) -> impl PinInit<Self, Error> {
             default: false,
             description: "Keep the GSP-RM log buffers in debugfs after their GPU is unbound",
         },
+        bind_gsp: bool {
+            default: !cfg!(CONFIG_DRM_NOUVEAU) || !cfg!(CONFIG_DRM_NOUVEAU_BIND_GSP),
+            description: "Bind to GSP-capable GPUs, making nova-core the default NVIDIA driver",
+        },
     },
 }
 

-- 
2.56.1

