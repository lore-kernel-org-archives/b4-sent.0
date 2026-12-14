From: Adam Elkerkouri <adamelkerkouri@protonmail.com>
Date: Sun, 13 Dec 2026 23:28:53 -0500
Subject: [PATCH] gpu: nova-core: fwsec: use zerocopy instead of
 transmute::FromBytes
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-nova-fwsec-zerocopy-v1-1-f0ec32ca3506@protonmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQ6CMBBA0auQWTOJLQHBqxAXME5lWLSkA6gQ7
 m6V5Vv8v4NyFFa4ZTtEXkUl+ASTZ0BD55+M8kgGe7GVsaZAH9YO3UuZcOMYKEwfdL0prw2RLWq
 CVE6Rnbz/1/Z+Wpd+ZJp/KziOL0hZdFp3AAAA
X-Change-ID: 20261213-nova-fwsec-zerocopy-fb1579cc238c
To: Danilo Krummrich <dakr@kernel.org>, 
 Alexandre Courbot <acourbot@nvidia.com>, Alice Ryhl <aliceryhl@google.com>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>, 
 Miguel Ojeda <ojeda@kernel.org>, Boqun Feng <boqun@kernel.org>, 
 Gary Guo <gary@garyguo.net>, 
 =?utf-8?q?Bj=C3=B6rn_Roy_Baron?= <bjorn3_gh@protonmail.com>, 
 Benno Lossin <lossin@kernel.org>, Andreas Hindborg <a.hindborg@kernel.org>, 
 Trevor Gross <tmgross@umich.edu>, 
 Daniel Almeida <daniel.almeida@collabora.com>, 
 Tamir Duberstein <tamird@kernel.org>, 
 =?utf-8?q?Onur_=C3=96zkan?= <work@onurozkan.dev>
Cc: nova-gpu@lists.linux.dev, dri-devel@lists.freedesktop.org, 
 linux-kernel@vger.kernel.org, rust-for-linux@vger.kernel.org, 
 Adam Elkerkouri <adamelkerkouri@protonmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797222538; l=5901;
 i=adamelkerkouri@protonmail.com; s=20261214; h=from:subject:message-id;
 bh=RfS+Aulnz0W2h+ykcFPVD+j6bQI3DQXS+uAJvDYx3Vw=;
 b=uG9wm14YW985MZaYlzOcuJucvReu0publM6kZhTiV5xB9zsSXjhddWUN+BoMHLzZUi3WX6OUS
 cPk9r9apJ8vBFcTueB4orQLLjIU3p7y6b6VjuDf/pVEYpGnHHyqZJ36
X-Developer-Key: i=adamelkerkouri@protonmail.com; a=ed25519;
 pk=JJcwQpNXHVp0TYchOFfkloRHN1eYa1dhGinoWza9tjs=
X-Endpoint-Received: by B4 Relay for adamelkerkouri@protonmail.com/20261214 with auth_id=1868
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Replace the manual `unsafe impl`s of `transmute::{FromBytes, AsBytes}`
with `zerocopy` derives, and switch callers to `ref_from_prefix()` and
`mut_from_prefix()`. This lets the compiler check the layout instead of
relying on `SAFETY` comments. No functional change intended.

Converted using Claude. I have reviewed and compiled, I have not
runtime-tested.

Suggested-by: Miguel Ojeda <ojeda@kernel.org>
Link: https://github.com/Rust-for-Linux/linux/issues/1241
Signed-off-by: Adam Elkerkouri <adamelkerkouri@protonmail.com>
---
 drivers/gpu/nova-core/firmware/fwsec.rs | 52 ++++++++++-----------------------
 1 file changed, 16 insertions(+), 36 deletions(-)

diff --git a/drivers/gpu/nova-core/firmware/fwsec.rs b/drivers/gpu/nova-core/firmware/fwsec.rs
index db6aa0a70370..3c541aa2e427 100644
--- a/drivers/gpu/nova-core/firmware/fwsec.rs
+++ b/drivers/gpu/nova-core/firmware/fwsec.rs
@@ -21,10 +21,11 @@
     },
     num::casts::FromSafeCast,
     prelude::*,
-    transmute::{
-        AsBytes,
-        FromBytes, //
-    },
+};
+
+use zerocopy_derive::{
+    Immutable,
+    KnownLayout, //
 };
 
 use crate::{
@@ -51,26 +52,22 @@
 const NVFW_FALCON_APPIF_ID_DMEMMAPPER: u32 = 0x4;
 
 #[repr(C)]
-#[derive(Debug)]
+#[derive(Debug, FromBytes, KnownLayout, Immutable)]
 struct FalconAppifHdrV1 {
     version: u8,
     header_size: u8,
     entry_size: u8,
     entry_count: u8,
 }
-// SAFETY: Any byte sequence is valid for this struct.
-unsafe impl FromBytes for FalconAppifHdrV1 {}
 
 #[repr(C, packed)]
-#[derive(Debug)]
+#[derive(Debug, FromBytes, KnownLayout, Immutable)]
 struct FalconAppifV1 {
     id: u32,
     dmem_base: u32,
 }
-// SAFETY: Any byte sequence is valid for this struct.
-unsafe impl FromBytes for FalconAppifV1 {}
 
-#[derive(Debug)]
+#[derive(Debug, FromBytes, IntoBytes, KnownLayout)]
 #[repr(C, packed)]
 struct FalconAppifDmemmapperV3 {
     signature: u32,
@@ -91,12 +88,8 @@ struct FalconAppifDmemmapperV3 {
     ucode_cmd_mask1: u32,
     multi_tgt_tbl: u32,
 }
-// SAFETY: Any byte sequence is valid for this struct.
-unsafe impl FromBytes for FalconAppifDmemmapperV3 {}
-// SAFETY: This struct doesn't contain uninitialized bytes and doesn't have interior mutability.
-unsafe impl AsBytes for FalconAppifDmemmapperV3 {}
 
-#[derive(Debug)]
+#[derive(Debug, FromBytes, IntoBytes, KnownLayout)]
 #[repr(C, packed)]
 struct ReadVbios {
     ver: u32,
@@ -105,12 +98,8 @@ struct ReadVbios {
     size: u32,
     flags: u32,
 }
-// SAFETY: Any byte sequence is valid for this struct.
-unsafe impl FromBytes for ReadVbios {}
-// SAFETY: This struct doesn't contain uninitialized bytes and doesn't have interior mutability.
-unsafe impl AsBytes for ReadVbios {}
 
-#[derive(Debug)]
+#[derive(Debug, FromBytes, IntoBytes, KnownLayout)]
 #[repr(C, packed)]
 struct FrtsRegion {
     ver: u32,
@@ -119,22 +108,15 @@ struct FrtsRegion {
     size: u32,
     ftype: u32,
 }
-// SAFETY: Any byte sequence is valid for this struct.
-unsafe impl FromBytes for FrtsRegion {}
-// SAFETY: This struct doesn't contain uninitialized bytes and doesn't have interior mutability.
-unsafe impl AsBytes for FrtsRegion {}
 
 const NVFW_FRTS_CMD_REGION_TYPE_FB: u32 = 2;
 
+#[derive(FromBytes, IntoBytes, KnownLayout)]
 #[repr(C, packed)]
 struct FrtsCmd {
     read_vbios: ReadVbios,
     frts_region: FrtsRegion,
 }
-// SAFETY: Any byte sequence is valid for this struct.
-unsafe impl FromBytes for FrtsCmd {}
-// SAFETY: This struct doesn't contain uninitialized bytes and doesn't have interior mutability.
-unsafe impl AsBytes for FrtsCmd {}
 
 const NVFW_FALCON_APPIF_DMEMMAPPER_CMD_FRTS: u32 = 0x15;
 const NVFW_FALCON_APPIF_DMEMMAPPER_CMD_SB: u32 = 0x19;
@@ -153,11 +135,9 @@ pub(crate) enum FwsecCommand {
 
 /// A single signature that can be patched into a FWSEC image.
 #[repr(transparent)]
+#[derive(FromBytes)]
 pub(crate) struct Bcrt30Rsa3kSignature([u8; BCRT30_RSA3K_SIG_SIZE]);
 
-/// SAFETY: A signature is just an array of bytes.
-unsafe impl FromBytes for Bcrt30Rsa3kSignature {}
-
 impl From<[u8; BCRT30_RSA3K_SIG_SIZE]> for Bcrt30Rsa3kSignature {
     fn from(sig: [u8; BCRT30_RSA3K_SIG_SIZE]) -> Self {
         Self(sig)
@@ -238,7 +218,7 @@ fn new_fwsec(bios: &Vbios, cmd: FwsecCommand) -> Result<Self> {
 
         let hdr = ucode
             .get(hdr_offset..)
-            .and_then(FalconAppifHdrV1::from_bytes_prefix)
+            .and_then(|b| FalconAppifHdrV1::ref_from_prefix(b).ok())
             .ok_or(EINVAL)?
             .0;
 
@@ -256,7 +236,7 @@ fn new_fwsec(bios: &Vbios, cmd: FwsecCommand) -> Result<Self> {
 
             let app = ucode
                 .get(entry_offset..)
-                .and_then(FalconAppifV1::from_bytes_prefix)
+                .and_then(|b| FalconAppifV1::ref_from_prefix(b).ok())
                 .ok_or(EINVAL)?
                 .0;
 
@@ -273,7 +253,7 @@ fn new_fwsec(bios: &Vbios, cmd: FwsecCommand) -> Result<Self> {
 
             let dmem_mapper = ucode
                 .get_mut(dmem_mapper_offset..)
-                .and_then(FalconAppifDmemmapperV3::from_bytes_mut_prefix)
+                .and_then(|b| FalconAppifDmemmapperV3::mut_from_prefix(b).ok())
                 .ok_or(EINVAL)?
                 .0;
 
@@ -291,7 +271,7 @@ fn new_fwsec(bios: &Vbios, cmd: FwsecCommand) -> Result<Self> {
 
             let frts_cmd = ucode
                 .get_mut(frts_cmd_offset..)
-                .and_then(FrtsCmd::from_bytes_mut_prefix)
+                .and_then(|b| FrtsCmd::mut_from_prefix(b).ok())
                 .ok_or(EINVAL)?
                 .0;
 

---
base-commit: dafa9218c3bfdef1d86111e4d2c298cb37a1aea3
change-id: 20261213-nova-fwsec-zerocopy-fb1579cc238c

Best regards,
--  
Adam Elkerkouri <adamelkerkouri@protonmail.com>

