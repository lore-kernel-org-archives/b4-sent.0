From: Alvin Sun <alvin.sun@linux.dev>
Subject: [PATCH v8 0/9] drm/tyr: add VM and BO ioctl support
Date: Tue, 15 Dec 2026 07:47:43 +0800
Message-Id: <20261215-tyr-ioctls-v8-0-d37cfdea70e6@linux.dev>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAB+AIGsC/2XR326DIBQG8FdpuB4NHAWlV32PpRf8nWRVN0Cja
 fruw7psGi8P5MdHvvNA0QZvI7qcHijY0Uffd3mo305IN7L7sNibPCMgwIkgFKc5YN/rdI/YUWI
 dMVo5yVEGSkaLVZCdbhZiQovDEBPu7JSW+69gnZ9eYe+3PDc+pj7Mr+yxWE5/Y0BsY8YCEwxcM
 OYUpdSw6+d8910fz7pDyztj+WcpAbKzZbYVKY2tKiMBioNlW1vtLMuWCeOsqLUi5Gj5v6Vk/2e
 erYJacOVAFVocbLWxADtbZVtIkI5DqYSAa5bDdDZ2RLfn2mOw30PeVVrLXJvXfdv6dDnJkuZFc
 eMUK2kWzx/L+zdE5QEAAA==
X-Change-ID: 20260901-tyr-ioctls-f10ef0dcbfa6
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797292802; l=7181;
 i=alvin.sun@linux.dev; s=20260317; h=from:subject:message-id;
 bh=VSXhz21CPTHmdizj9KRy3sX4T23f9PHvrFO8DnGK8wo=;
 b=a88wJsos2mjNzbAV94brvwQcLeU7wa7RjkYmZTj6xL9Zpqqffmxfod4zEGMP5+ad1O1hcPx17
 1zSuocXRaknALse4UJRpjzZRo9nd0AS0CKqgx0fY6HUYyOTTHTZGK0y
X-Developer-Key: i=alvin.sun@linux.dev; a=ed25519;
 pk=CHcwQp8GSoj25V/L1ZWNSQjWp9eSIb0s9LKr0Nm3WuE=
X-Endpoint-Received: by B4 Relay for alvin.sun@linux.dev/20260317 with auth_id=684
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add the VM and BO ioctls to the Tyr driver, aligning its userspace
interface with Panthor.

The series is based on drm-rust-next, which carries the pinned
registration data and the dma-buf import fixes it builds on.

The Panthor GEM and VM IGT tests pass on an RK3588S device. The group
tests are not supported yet.

A branch with the full series is available at:
https://gitlab.freedesktop.org/alvinsun039/linux/-/tree/tyr-ioctls

Signed-off-by: Ke Sun <sunke@kylinos.cn>
---
Changes in v8:
- Rebase onto drm-rust-next, which now has the va_bits clamp plus the
  pinned registration data and dma-buf v4 merged, so the series has no
  prerequisites (Deborah).
- Drop the coherent flag and the DMA attribute patch, move the sg_table()
  flush into the BO helpers, and make WB_MMAP a separate patch with a
  creation-flags getter for BO_MMAP_OFFSET (Daniel, Deborah).
- Return EBUSY when the VM pool is exhausted, as Panthor does (Deborah).
- Simplify the VM pool: drop the stored device, call as_u32() before
  acquire(), return Result from remove(), and report conflicts through
  vm.dev() (Daniel).
- task_size() returns size_t; widen with from_safe_cast()/from_u64() at
  the call sites (Daniel).
- Copy the VM_BIND ops into a pre-sized KVVec after validating the VM id
  (sashiko, Deborah).
- Keep the Arc<Vm> across the ops copy, so a concurrent VM_DESTROY plus
  VM_CREATE cannot redirect the ops to a new VM.
- Mark the VM unusable when a VM_BIND operation fails (sashiko).
- Rewrite the VA layout and VM ioctl commit messages (Daniel).
- Link to v7: https://patch.msgid.link/20261122-tyr-ioctls-v7-0-3a2af624b992@linux.dev

Changes in v7:
- Rebase onto v3 of Danilo's lifetime-parameterized DRM File private
  data series and v3 of his WaitQueue series.
- Fix IdPool 32-bit off-by-one in VmPool::new(): size the pool with
  IdPool::with_capacity(MAX_VMS_PER_FILE + 1) so all 32 VMs can be
  allocated on 32-bit builds.
- Fix a vm_bo leak in map_bo_range() when VM_BIND races with VM
  teardown: run the deferred GPUVM BO cleanup even when the bind is
  rejected, so the orphaned vm_bo is always flushed.
- Link to v6: https://patch.msgid.link/20261109-tyr-ioctls-v6-0-b2896bf2b3c9@kylinos.cn

Changes in v6:
- Rebase onto v2 of Danilo's lifetime-parameterized DRM File private
  data series and use the Driver::File<'a> associated type instead of
  ForLt.
- Drop the unrelated Firmware::new closure rework from the VM
  specifications patch (Deborah).
- Merge the write-combine and WB_MMAP patches into one, with the full
  should_map_wc() helper in a single place (Deborah).
- Accept DRM_PANTHOR_BO_WB_MMAP directly in the BO_CREATE patch,
  reject NO_MMAP combined with WB_MMAP, and return EOPNOTSUPP for
  unsupported requests such as an exclusive VM (Deborah).
- Pass the bound device from file.inner_with() to new_object() and
  drop the unsafe as_bound() access (Deborah).
- Expose all three DmaAttr values as constants instead of providing
  is_coherent() (Deborah).
- Validate the VM id before the empty-ops early return in VM_BIND and
  reject sync objects before the size check, as in Panthor (Deborah).
- Require an exact ops stride for now, use from_safe_cast for the id
  and size conversions, and add TODO notes for variable strides and
  zerocopy FromBytes (Deborah).
- Link to v5: https://patch.msgid.link/20261027-tyr-ioctls-v5-0-59dfe98cb003@kylinos.cn

Changes in v5:
- Replace the mm-based task_size() (always returned 0) with Sami's
  CurrentTask::task_size() implementation (Deborah, Alice).
- Use from_safe_cast() for the id conversions and annotate the AddError
  fields so the VM pool patch compiles on its own (Deborah).
- Store a clone on pool conflicts and return the caller's VM instead of
  expect()-ing (Deborah).
- Drop the redundant project() in PinnedDrop (Deborah).
- Fix the rustfmt issues found in the series (Deborah).
- Link to v4: https://patch.msgid.link/20261020-tyr-ioctls-v4-0-704de77da223@kylinos.cn

Changes in v4:
- Rework VmPool teardown: add() returns an AddError the caller owns,
  a conflicting stored VM is killed with EBUSY, and remove() kills
  before the ID is reused (Daniel, Deborah).
- Wrap dev_dma_attr in a DmaAttr type with dma_attr()/is_coherent()
  and rename the patch accordingly (Danilo).
- Fetch the sg_table unconditionally in new_object() and drop the
  conditional flush call (Daniel).
- Use dev_dbg!() instead of dev_err!() for user-input validation and
  EOPNOTSUPP for the async VM_BIND path (Daniel).
- Drop the pr_err!() calls from the VM specification patch (Daniel).
- Link to v3: https://patch.msgid.link/20260929-tyr-ioctls-v3-0-26955fb111d5@kylinos.cn

Changes in v3:
- Drop the VmOwner wrapper and kill VMs explicitly on destroy and
  file close (Deborah).
- Add Sami Tolvanen's buffer cache-management patches: coherent
  devices map buffers cached, write-combine buffers flush at
  creation, and BO_CREATE accepts WB_MMAP.
- Drop the new_dummy_object refactor; the dummy object stays a direct
  Bo::new since new_object now fetches the sgtable for write-combine
  buffers.
- Document the LargeSizeConstants trait in the sizes patch (Miguel).
- Misc commit message and comment cleanups.
- Link to v2: https://lore.kernel.org/r/20260908-tyr-ioctls-v2-0-88bea777df67@kylinos.cn

Changes in v2:
- Fold the VM pool into vm.rs and cap it at 32 VMs per file (Deborah).
- Add VmOwner so a VM is killed exactly once on drop, regardless of
  remaining references (Daniel).
- Replace the VmSpec enum with new_for_fw()/new_for_user()
  constructors (Daniel).
- Parse VM_BIND op types via VmBindOpType and use the kernel
  Atomic<bool> for the unusable flag (Daniel).
- Use PAGE_SIZE for the dummy object size (Daniel).
- Rename BoData::create_flags() to flags() (Daniel).
- Report VA-split failures with dev_err! at the caller.
- Link to v1: https://lore.kernel.org/r/20260902-tyr-ioctls-v1-0-e0fdbf8bd108@kylinos.cn

---
Alvin Sun (8):
      rust: sizes: add SZ_4G constant
      rust: sync: arc: relax `ForeignOwnable` for `Arc<T>`
      drm/tyr: add per-file VM pool
      drm/tyr: add VA layouts for the MCU VM and user VMs
      drm/tyr: add BO creation and lookup helpers
      drm/tyr: honor the WB_MMAP BO flag
      drm/tyr: add VM-related ioctls
      drm/tyr: add BO-related ioctls

Sami Tolvanen (1):
      rust: task: add task_size()

 drivers/gpu/drm/tyr/driver.rs   |  10 +-
 drivers/gpu/drm/tyr/file.rs     | 390 +++++++++++++++++++++++++++++++++++++++-
 drivers/gpu/drm/tyr/fw.rs       |   3 +-
 drivers/gpu/drm/tyr/gem.rs      |  60 ++++++-
 drivers/gpu/drm/tyr/vm.rs       | 370 ++++++++++++++++++++++++++++++++++++--
 rust/bindings/bindings_helper.h |   1 +
 rust/helpers/task.c             |   6 +
 rust/kernel/sizes.rs            |  12 ++
 rust/kernel/sync/arc.rs         |  12 +-
 rust/kernel/task.rs             |  12 ++
 10 files changed, 839 insertions(+), 37 deletions(-)
---
base-commit: a419016dfb5419993790b900be28ab9ef88b601e
change-id: 20260901-tyr-ioctls-f10ef0dcbfa6

Best regards,
--  
Alvin Sun <alvin.sun@linux.dev>

