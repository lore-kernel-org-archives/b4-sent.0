From: Alvin Sun <alvin.sun@linux.dev>
Date: Tue, 15 Dec 2026 07:47:48 +0800
Subject: [PATCH v8 5/9] drm/tyr: add VA layouts for the MCU VM and user VMs
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261215-tyr-ioctls-v8-5-d37cfdea70e6@linux.dev>
References: <20261215-tyr-ioctls-v8-0-d37cfdea70e6@linux.dev>
In-Reply-To: <20261215-tyr-ioctls-v8-0-d37cfdea70e6@linux.dev>
To: Miguel Ojeda <ojeda@kernel.org>, Boqun Feng <boqun@kernel.org>, 
 Gary Guo <gary@garyguo.net>, 
 =?utf-8?q?Bj=C3=B6rn_Roy_Baron?= <bjorn3_gh@protonmail.com>, 
 Benno Lossin <lossin@kernel.org>, Andreas Hindborg <a.hindborg@kernel.org>, 
 Alice Ryhl <aliceryhl@google.com>, Trevor Gross <tmgross@umich.edu>, 
 Danilo Krummrich <dakr@kernel.org>, 
 Daniel Almeida <daniel.almeida@collabora.com>, 
 Tamir Duberstein <tamird@kernel.org>, 
 Alexandre Courbot <acourbot@nvidia.com>, 
 =?utf-8?q?Onur_=C3=96zkan?= <work@onurozkan.dev>, 
 Lyude Paul <lyude@redhat.com>, David Airlie <airlied@gmail.com>, 
 Simona Vetter <simona@ffwll.ch>
Cc: Sami Tolvanen <samitolvanen@google.com>, rust-for-linux@vger.kernel.org, 
 dri-devel@lists.freedesktop.org, Ke Sun <sunke@kylinos.cn>, 
 Alvin Sun <alvin.sun@linux.dev>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797292802; l=10729;
 i=alvin.sun@linux.dev; s=20260317; h=from:subject:message-id;
 bh=SYlVac5xGoFGb/SAOyBYZ0LR/1F0F9vuxHTY+X5xgt8=;
 b=dbWiDkFpxtmLAZSgAxMUsPLW2ntwxL9ebS9r19icT76DMiF5xo9knOMMIUwi9J8NrQh1OK1o+
 c9s7/g+323yA9cUzvZl/QJ8DOh/JtNuL8ZrVaT2krkxRokm33ashOys
X-Developer-Key: i=alvin.sun@linux.dev; a=ed25519;
 pk=CHcwQp8GSoj25V/L1ZWNSQjWp9eSIb0s9LKr0Nm3WuE=
X-Endpoint-Received: by B4 Relay for alvin.sun@linux.dev/20260317 with auth_id=684
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Vm::new() creates a VM that spans the whole GPU address range,
0..1 << va_bits. Its only caller creates the MCU VM.

User VMs, which VM_CREATE adds later in this series, cannot use that
range as is, because the uAPI splits a user VM in two. User space gets
the lower part, and the kernel keeps the rest for objects it maps into
the VM. The MCU VM does not need the whole range either, since firmware
sections are mapped at 32-bit addresses and Panthor creates this VM
with a 4 GiB range.

Add VmLayout, which holds the full range of a VM and its user part, and
replace Vm::new() with two constructors:

- Vm::new_for_fw() covers 0..4G and has no user part.
- Vm::new_for_user() covers the whole GPU range and splits it with
  VmLayout::compute().

The split follows panthor_vm_create_check_args() and leaves the kernel
at least 256 MiB.

Signed-off-by: Alvin Sun <alvin.sun@linux.dev>
Reviewed-by: Daniel Almeida <daniel.almeida@collabora.com>
---
 drivers/gpu/drm/tyr/fw.rs |   3 +-
 drivers/gpu/drm/tyr/vm.rs | 167 +++++++++++++++++++++++++++++++++++++++++-----
 2 files changed, 153 insertions(+), 17 deletions(-)

diff --git a/drivers/gpu/drm/tyr/fw.rs b/drivers/gpu/drm/tyr/fw.rs
index 19607c50d5953..f069af75c8c00 100644
--- a/drivers/gpu/drm/tyr/fw.rs
+++ b/drivers/gpu/drm/tyr/fw.rs
@@ -51,7 +51,6 @@
         KernelBoVaAlloc, //
     },
     gpu::GpuInfo,
-
     mmu::Mmu,
     regs::{
         gpu_control::{
@@ -230,7 +229,7 @@ pub(crate) fn new<'a, 'res>(
     ) -> impl PinInit<Self, Error> + use<'a, 'mmu, 'res> {
         try_pin_init!(Self {
             iomem,
-            vm <- Vm::new(dev, ddev, mmu, gpu_info),
+            vm <- Vm::new_for_fw(dev, ddev, mmu, gpu_info),
             sections: {
                 let vm = vm.get_ref();
                 vm.activate()?;
diff --git a/drivers/gpu/drm/tyr/vm.rs b/drivers/gpu/drm/tyr/vm.rs
index 81fad916241e0..b28868627646e 100644
--- a/drivers/gpu/drm/tyr/vm.rs
+++ b/drivers/gpu/drm/tyr/vm.rs
@@ -8,6 +8,7 @@
 //! mapped into hardware address space (AS) slots for GPU execution.
 
 use core::marker::PhantomData;
+use core::num::NonZeroU64;
 use core::ops::Range;
 
 use kernel::{
@@ -49,7 +50,10 @@
         Alignable,
         Alignment, //
     },
-    sizes::SizeConstants,
+    sizes::{
+        LargeSizeConstants,
+        SizeConstants, //
+    },
     sync::{
         aref::ARef,
         Arc,
@@ -181,6 +185,90 @@ fn try_from(value: u32) -> Result<Self, Self::Error> {
     }
 }
 
+/// User VA size request for a user VM.
+pub(crate) enum UserVaRequest {
+    /// Split based on `task_size()` and the GPU VA range.
+    Auto,
+    /// Caller-specified size; construction guarantees `> 0`.
+    Fixed(NonZeroU64),
+}
+
+impl UserVaRequest {
+    /// UAPI boundary normalization: `0` -> [`Auto`](Self::Auto).
+    #[expect(dead_code)]
+    pub(crate) fn from_uapi(v: u64) -> Self {
+        match NonZeroU64::new(v) {
+            Some(size) => Self::Fixed(size),
+            None => Self::Auto,
+        }
+    }
+}
+
+/// Final user/kernel VA layout for a VM.
+pub(crate) struct VmLayout {
+    /// Full GPU VA range covered by this VM.
+    pub(crate) full: Range<u64>,
+    /// User-accessible VA range. Empty for MCU VMs.
+    pub(crate) user: Range<u64>,
+}
+
+impl VmLayout {
+    /// Kernel VA range, reserved for future kernel object allocation.
+    #[expect(dead_code)]
+    pub(crate) fn kernel(&self) -> Range<u64> {
+        self.user.end..self.full.end
+    }
+
+    /// Compute a user/kernel split for a user VM from the full GPU VA range and
+    /// a user request.
+    pub(crate) fn compute(full: Range<u64>, req: UserVaRequest) -> Result<Self> {
+        // Minimum VA space reserved for kernel objects (heaps, ring buffers, ...).
+        const MIN_KERNEL_VA: u64 = u64::SZ_256M;
+
+        if full.end <= MIN_KERNEL_VA {
+            return Err(EINVAL);
+        }
+
+        let user_max = full.end - MIN_KERNEL_VA;
+
+        let user_end = match req {
+            UserVaRequest::Fixed(v) => {
+                let user_size = v.get();
+                if user_size > user_max {
+                    return Err(EINVAL);
+                }
+                user_size
+            }
+            UserVaRequest::Auto => {
+                let task_size = u64::from_safe_cast(current!().task_size());
+                let candidate = if task_size < full.end {
+                    task_size
+                } else {
+                    // If the range exceeds 4G, split it in two so CPU and
+                    // GPU share the same addresses (SVM).
+                    if full.end > u64::SZ_4G {
+                        full.end / 2
+                    } else {
+                        user_max
+                    }
+                };
+                candidate.min(user_max)
+            }
+        };
+
+        let delta = full.end - user_end;
+        // Pick a kernel VA range that's a power of two, to have a clear split.
+        let kernel_va_range = 1u64 << delta.ilog2();
+        let kernel_va_start = full.end - kernel_va_range;
+        let full_start = full.start;
+
+        Ok(Self {
+            full,
+            user: full_start..kernel_va_start,
+        })
+    }
+}
+
 /// Arguments for a virtual memory map operation.
 struct VmMapArgs<'res> {
     /// Access permissions and caching behavior for the mapping.
@@ -437,21 +525,68 @@ pub(crate) struct Vm<'a, 'res> {
     /// Non-core part of the GPUVM. Can be used for stuff that doesn't modify the
     /// internal mapping tree, like GpuVm::obtain()
     gpuvm: ARef<GpuVm<GpuVmData<'res>>>,
-    /// VA range for this VM.
-    va_range: Range<u64>,
+    /// VA layout for this VM.
+    pub(crate) layout: VmLayout,
 }
 
 impl<'a, 'res> Vm<'a, 'res> {
-    /// Creates a new GPU virtual address space.
+    /// Creates the MCU/firmware VM.
     ///
-    /// The VM is initialized with a page table configured according to the GPU's
-    /// address translation capabilities and registered with the GPUVM framework.
-    pub(crate) fn new<'b>(
+    /// The MCU VM is entirely kernel-managed: it has no user-accessible range.
+    pub(crate) fn new_for_fw<'b>(
         dev: &'res Device<Bound>,
         ddev: &'b TyrDrmDevice,
         mmu: &'a Mmu<'res>,
         gpu_info: &'b GpuInfo,
     ) -> impl PinInit<Self, Error> + 'b
+    where
+        'a: 'b,
+    {
+        // As in panthor: the CSF MCU is a Cortex-M7 and can only address 4G.
+        let layout = VmLayout {
+            full: 0..u64::SZ_4G,
+            user: 0..0u64,
+        };
+        Self::new_internal(dev, ddev, mmu, gpu_info, layout)
+    }
+
+    /// Creates a user VM, splitting the GPU VA range per `user_va`.
+    #[expect(dead_code)]
+    pub(crate) fn new_for_user<'b>(
+        dev: &'res Device<Bound>,
+        ddev: &'b TyrDrmDevice,
+        mmu: &'a Mmu<'res>,
+        gpu_info: &'b GpuInfo,
+        user_va: UserVaRequest,
+    ) -> impl PinInit<Self, Error> + 'b
+    where
+        'a: 'b,
+    {
+        pin_init::pin_init_scope(move || {
+            let mmu_features = MMU_FEATURES::from_raw(gpu_info.mmu_features);
+            let va_bits = mmu_features.va_bits().get();
+            let range = 0..(1u64 << va_bits);
+
+            let layout = VmLayout::compute(range.clone(), user_va).inspect_err(|_| {
+                dev_dbg!(
+                    dev,
+                    "Failed to split GPU VA range {:#x}..{:#x} into user and kernel regions\n",
+                    range.start,
+                    range.end
+                );
+            })?;
+            Ok(Self::new_internal(dev, ddev, mmu, gpu_info, layout))
+        })
+    }
+
+    /// Initializes a VM with the given layout.
+    fn new_internal<'b>(
+        dev: &'res Device<Bound>,
+        ddev: &'b TyrDrmDevice,
+        mmu: &'a Mmu<'res>,
+        gpu_info: &'b GpuInfo,
+        layout: VmLayout,
+    ) -> impl PinInit<Self, Error> + 'b
     where
         'a: 'b,
     {
@@ -460,7 +595,6 @@ pub(crate) fn new<'b>(
             let va_bits = mmu_features.va_bits().get();
             let pa_bits = mmu_features.pa_bits().get();
 
-            let range = 0..(1u64 << va_bits);
             let reserve_range = 0..0u64;
 
             // dummy_obj is used to initialize the GPUVM tree.
@@ -472,7 +606,7 @@ pub(crate) fn new<'b>(
                 c"Tyr::GpuVm",
                 ddev,
                 &*dummy_obj,
-                range.clone(),
+                layout.full.clone(),
                 reserve_range,
                 GpuVmData::<'res> {
                     pt_out_of_sync: 0..0,
@@ -492,7 +626,7 @@ pub(crate) fn new<'b>(
                 mmu,
                 gpuvm,
                 gpuvm_unique <- new_mutex!(gpuvm_unique),
-                va_range: range,
+                layout,
             }))
         })
     }
@@ -523,7 +657,10 @@ pub(crate) fn kill(&self) {
         // TODO: Turn the VM into a state where it can't be used.
         let _ = self.deactivate();
         let _ = self
-            .unmap_range(self.va_range.start, self.va_range.end - self.va_range.start)
+            .unmap_range(
+                self.layout.full.start,
+                self.layout.full.end - self.layout.full.start,
+            )
             .inspect_err(|e| {
                 dev_err!(self.dev, "Failed to unmap range during deactivate: {:?}", e);
             });
@@ -660,14 +797,14 @@ pub(crate) fn unmap_range(&self, va: u64, size: u64) -> Result {
 
         let end = va.checked_add(size).ok_or(EINVAL)?;
 
-        if va < self.va_range.start || end > self.va_range.end {
+        if va < self.layout.full.start || end > self.layout.full.end {
             dev_err!(
                 self.dev,
                 "Unmap range {:#x}..{:#x} exceeds VM range {:#x}..{:#x}",
                 va,
                 end,
-                self.va_range.start,
-                self.va_range.end
+                self.layout.full.start,
+                self.layout.full.end
             );
             return Err(EINVAL);
         }
@@ -677,7 +814,7 @@ pub(crate) fn unmap_range(&self, va: u64, size: u64) -> Result {
             region: va..end,
         };
 
-        let full_vm = va == self.va_range.start && end == self.va_range.end;
+        let full_vm = va == self.layout.full.start && end == self.layout.full.end;
 
         let mut resources = VmOpResources {
             preallocated_gpuvas: if full_vm {

-- 
2.43.0

