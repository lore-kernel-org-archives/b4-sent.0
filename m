From: Joseph Zhao <zhaozihan542259545@gmail.com>
Date: Tue, 15 Dec 2026 05:10:22 -0800
Subject: [PATCH] rust: sync: atomic: Add wrapping arithmetic tests
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261215-rust-atomic-wrapping-tests-v1-1-1639a3850563@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQqDMBCF4avIrDtgUi3Yq5QuknSiU2gMmWgF8
 e5N7PJ/PL4dhBKTwL3ZIdHKwnMooS4NuMmEkZBfpUG3+qa06jEtktHk+cMOv8nEyGHETJIFh77
 1/krdoG0HBYiJPG8n/nj+Wxb7JperWB/WCKFNJripTqcdaMtwHD9pKC5RmgAAAA==
X-Change-ID: 20261215-rust-atomic-wrapping-tests-950ff3e492b4
To: Will Deacon <will@kernel.org>, Peter Zijlstra <peterz@infradead.org>, 
 Boqun Feng <boqun@kernel.org>, Mark Rutland <mark.rutland@arm.com>, 
 Gary Guo <gary@garyguo.net>, Alice Ryhl <aliceryhl@google.com>, 
 Lyude Paul <lyude@redhat.com>, 
 Daniel Almeida <daniel.almeida@collabora.com>, 
 =?utf-8?q?Onur_=C3=96zkan?= <work@onurozkan.dev>, 
 Miguel Ojeda <ojeda@kernel.org>, 
 =?utf-8?q?Bj=C3=B6rn_Roy_Baron?= <bjorn3_gh@protonmail.com>, 
 Benno Lossin <lossin@kernel.org>, Andreas Hindborg <a.hindborg@kernel.org>, 
 Trevor Gross <tmgross@umich.edu>, Danilo Krummrich <dakr@kernel.org>, 
 Tamir Duberstein <tamird@kernel.org>, 
 Alexandre Courbot <acourbot@nvidia.com>
Cc: linux-kernel@vger.kernel.org, rust-for-linux@vger.kernel.org, 
 Joseph Zhao <zhaozihan542259545@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797340225; l=2085;
 i=zhaozihan542259545@gmail.com; s=linux-b4; h=from:subject:message-id;
 bh=0smWO0Srw5kCJzrB0ryWPd991sNkAg5QcKGfw+tn8JU=;
 b=eUgN9om282qFUb/46vojyZfdFdO0ETa7ZnQhRxZuurQEegRs+JgP/iVbkJxy91SsmaI4+I+0A
 +Hm4Xf2/NzBClRCxzK6RumqzpuC4aarUzqtW+Jfv/1facFNP01ES8fU
X-Developer-Key: i=zhaozihan542259545@gmail.com; a=ed25519;
 pk=tlGTSIf4t9+d81ly063uxsNr6Dmmf3cpkEiZ3ua2sXU=
X-Endpoint-Received: by B4 Relay for zhaozihan542259545@gmail.com/linux-b4 with auth_id=1886
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The existing atomic arithmetic tests do not cover integer wraparound.

Extend atomic_arithmetic_tests() to verify that fetch_add(), fetch_sub()
wrap correctly at the bounds of signed and unsigned integer types. Also
check that fetch_add() and fetch_sub() return the original value.

Tested with the rust_atomics KUnit suite on arm64 under QEMU.

Signed-off-by: Joseph Zhao <zhaozihan542259545@gmail.com>
---
 rust/kernel/sync/atomic/predefine.rs | 23 +++++++++++++++++++++++
 1 file changed, 23 insertions(+)

diff --git a/rust/kernel/sync/atomic/predefine.rs b/rust/kernel/sync/atomic/predefine.rs
index 3d63f40791fa..8204e182551f 100644
--- a/rust/kernel/sync/atomic/predefine.rs
+++ b/rust/kernel/sync/atomic/predefine.rs
@@ -168,6 +168,22 @@ macro_rules! for_each_type {
         }
     }
 
+    // Check that add and sub operations wrap around at the type's bounds.
+    macro_rules! check_wrapping {
+        ($integer_type:ty) => {{
+            let x = Atomic::new(<$integer_type>::MAX);
+
+            assert_eq!(<$integer_type>::MAX, x.fetch_add(1, Full));
+            assert_eq!(<$integer_type>::MIN, x.load(Relaxed));
+
+            assert_eq!(<$integer_type>::MIN, x.fetch_sub(1, Full));
+            assert_eq!(<$integer_type>::MAX, x.load(Relaxed));
+
+            x.add(1, Relaxed);
+            assert_eq!(<$integer_type>::MIN, x.load(Relaxed));
+        }};
+    }
+
     #[test]
     fn atomic_basic_tests() {
         for_each_type!(42 in [i8, i16, i32, i64, u32, u64, isize, usize] |v| {
@@ -273,6 +289,13 @@ fn atomic_arithmetic_tests() {
 
             assert_eq!(v + 25, x.load(Relaxed));
         });
+
+        check_wrapping!(i32);
+        check_wrapping!(i64);
+        check_wrapping!(u32);
+        check_wrapping!(u64);
+        check_wrapping!(isize);
+        check_wrapping!(usize);
     }
 
     #[test]

---
base-commit: 21227ca9c49b3755414b4cfc8e492538d1dee0a4
change-id: 20261215-rust-atomic-wrapping-tests-950ff3e492b4

Best regards,
--  
Joseph Zhao <zhaozihan542259545@gmail.com>

