From: =?utf-8?q?Jessica_H=C3=B6ck?= <thedirtypanda001@gmail.com>
Date: Fri, 11 Dec 2026 16:44:45 +0100
Subject: [PATCH] rust: sync: aref: document SAFETY comments in
 ARef::into_raw doctest
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
Message-Id: <20261211-my-rust-work-v1-1-7e4f5a6a0f6e@gmail.com>
X-B4-Tracking: v=1; b=H4sIAGwaHGsC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyDHUUlJIzE
 vPSU3UzU4B8JSMDIzNDI0ND3dxK3aLS4hLd8vyibF0zi0Rjs5Rkc6NUE1MloJaCotS0zAqwcdG
 xEH5xaVJWanIJyAyl2loAyS6M4HAAAAA=
X-Change-ID: 20261211-my-rust-work-68a36dc72e45
To: Boqun Feng <boqun@kernel.org>, Gary Guo <gary@garyguo.net>, 
 Alice Ryhl <aliceryhl@google.com>, Lyude Paul <lyude@redhat.com>, 
 Daniel Almeida <daniel.almeida@collabora.com>, 
 =?utf-8?q?Onur_=C3=96zkan?= <work@onurozkan.dev>, 
 Miguel Ojeda <ojeda@kernel.org>, 
 =?utf-8?q?Bj=C3=B6rn_Roy_Baron?= <bjorn3_gh@protonmail.com>, 
 Benno Lossin <lossin@kernel.org>, Andreas Hindborg <a.hindborg@kernel.org>, 
 Trevor Gross <tmgross@umich.edu>, Danilo Krummrich <dakr@kernel.org>, 
 Tamir Duberstein <tamird@kernel.org>, 
 Alexandre Courbot <acourbot@nvidia.com>
Cc: linux-kernel@vger.kernel.org, rust-for-linux@vger.kernel.org, 
 =?utf-8?q?Jessica_H=C3=B6ck?= <thedirtypanda001@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797004067; l=1710;
 i=thedirtypanda001@gmail.com; h=from:subject:message-id;
 bh=HJ40bGsuh+0Vs7XZbVJVEmFweZOVI8Rd4ATsA3SlX9Y=;
 b=dAoJp4xy8KJ6xIpEEcoc9xvC8t2a7IfvkcCroUa9BPi1gfIu1vLrosObLE1opOQrioW4rmdge
 9uBqaTcdBF8BwN34w15bopwVV7VlNZzhS48XHsVfFjoWtr0BVJJET01
X-Developer-Key: i=thedirtypanda001@gmail.com; a=ed25519;
 pk=r3RWSQDcZ1ZPSZzOZaryoWMxxfJPBDViV6zfaRNeO6Q=
X-Endpoint-Received: by B4 Relay for thedirtypanda001@gmail.com/default with auth_id=1840
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Replace the placeholder `// SAFETY: TODO.` comments in the
`ARef::into_raw` doctest with explicit safety justifications explaining
the zero-sized type and lifetime invariants of `Empty`.

Signed-off-by: Jessica Höck <thedirtypanda001@gmail.com>
---
 rust/kernel/sync/aref.rs | 7 +++++--
 1 file changed, 5 insertions(+), 2 deletions(-)

diff --git a/rust/kernel/sync/aref.rs b/rust/kernel/sync/aref.rs
index 9983ee085..7637fe721 100644
--- a/rust/kernel/sync/aref.rs
+++ b/rust/kernel/sync/aref.rs
@@ -129,7 +129,8 @@ pub unsafe fn from_raw(ptr: NonNull<T>) -> Self {
     ///
     /// struct Empty {}
     ///
-    /// # // SAFETY: TODO.
+    /// # // SAFETY: `Empty` is a zero-sized type with no destructor, and in this example the
+    /// # // instance outlives all `ARef<Empty>` references to it.
     /// unsafe impl AlwaysRefCounted for Empty {
     ///     fn inc_ref(&self) {}
     ///     unsafe fn dec_ref(_obj: NonNull<Self>) {}
@@ -137,7 +138,9 @@ pub unsafe fn from_raw(ptr: NonNull<T>) -> Self {
     ///
     /// let mut data = Empty {};
     /// let ptr = NonNull::<Empty>::new(&mut data).unwrap();
-    /// # // SAFETY: TODO.
+    /// # // SAFETY: `ptr` points to a valid `Empty` instance (whose refcount operations are
+    /// # // no-ops), and `data` is not accessed directly until ownership is reclaimed via
+    /// # // `into_raw`.
     /// let data_ref: ARef<Empty> = unsafe { ARef::from_raw(ptr) };
     /// let raw_ptr: NonNull<Empty> = ARef::into_raw(data_ref);
     ///

---
base-commit: 47af928073f8a29c20925e6a78beabc5b654724e
change-id: 20261211-my-rust-work-68a36dc72e45

Best regards,
--  
Jessica Höck <thedirtypanda001@gmail.com>

