From: =?utf-8?q?Jessica_H=C3=B6ck?= <thedirtypanda001@gmail.com>
Date: Fri, 11 Dec 2026 18:08:54 +0100
Subject: [PATCH] rust: print: document SAFETY comments and refine
 call_printk contract
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
Message-Id: <20261211-second-safety-todo-v1-1-c069590d0b07@gmail.com>
X-B4-Tracking: v=1; b=H4sIACUuHGsC/yXMMQ7CMAxA0atUnrFUWwilvQpiCIlD3SFBcUCgq
 ncnwPiG/zcwqSoG87BBlaealtxBhwHC4vNNUGM38MgnYiI0CSVHNJ+kvbGVWDC5kXkK7ugdQQ/
 vVZK+ftPz5W97XFcJ7XuCff8A1XR3wXYAAAA=
X-Change-ID: 20261211-second-safety-todo-f80229c84a81
To: Miguel Ojeda <ojeda@kernel.org>, Boqun Feng <boqun@kernel.org>, 
 Gary Guo <gary@garyguo.net>, 
 =?utf-8?q?Bj=C3=B6rn_Roy_Baron?= <bjorn3_gh@protonmail.com>, 
 Benno Lossin <lossin@kernel.org>, Andreas Hindborg <a.hindborg@kernel.org>, 
 Alice Ryhl <aliceryhl@google.com>, Trevor Gross <tmgross@umich.edu>, 
 Danilo Krummrich <dakr@kernel.org>, 
 Daniel Almeida <daniel.almeida@collabora.com>, 
 Tamir Duberstein <tamird@kernel.org>, 
 Alexandre Courbot <acourbot@nvidia.com>, 
 =?utf-8?q?Onur_=C3=96zkan?= <work@onurozkan.dev>
Cc: rust-for-linux@vger.kernel.org, 
 =?utf-8?q?Jessica_H=C3=B6ck?= <thedirtypanda001@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797008940; l=2386;
 i=thedirtypanda001@gmail.com; h=from:subject:message-id;
 bh=Nd9qquxYtwIG7uVPIVOK9EbD+zNwVeSz6y+ZgHfmp4Y=;
 b=NBkC/uvwRxQiydC2FwfVPxu6bxRXnUc5B/Dz0HWp7eiYcRx530yKmgO9ndE151ebEGgtSuAQp
 6MlFXP7RE9bBYmRmbCB+MrAQg+ovQoXxuz57KT+CWgGkln8nnZ8JQmL
X-Developer-Key: i=thedirtypanda001@gmail.com; a=ed25519;
 pk=r3RWSQDcZ1ZPSZzOZaryoWMxxfJPBDViV6zfaRNeO6Q=
X-Endpoint-Received: by B4 Relay for thedirtypanda001@gmail.com/default with auth_id=1840
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Replace the placeholder `// SAFETY: TODO.` comments in
`rust_fmt_argument` and `call_printk` with explicit safety
justifications.

Also tighten the `# Safety` contract of `call_printk` to explicitly
exclude `format_strings::CONT`, since `call_printk` passes two format
arguments (`%s` and `%pA`) whereas `CONT` only expects `%pA`.

Signed-off-by: Jessica Höck <thedirtypanda001@gmail.com>
---
 rust/kernel/print.rs | 14 ++++++++++----
 1 file changed, 10 insertions(+), 4 deletions(-)

diff --git a/rust/kernel/print.rs b/rust/kernel/print.rs
index 0d62beeed..0997fd850 100644
--- a/rust/kernel/print.rs
+++ b/rust/kernel/print.rs
@@ -29,7 +29,9 @@
     use fmt::Write;
     // SAFETY: The C contract guarantees that `buf` is valid if it's less than `end`.
     let mut w = unsafe { RawFormatter::from_ptrs(buf.cast(), end.cast()) };
-    // SAFETY: TODO.
+    // SAFETY: The C `%pA` format specifier contract guarantees that `ptr` points
+    // to a valid, properly aligned `fmt::Arguments<'_>` instance that remains
+    // alive for the duration of this call.
     let _ = w.write_fmt(unsafe { *ptr.cast::<fmt::Arguments<'_>>() });
     w.pos().cast()
 }
@@ -96,8 +98,8 @@ pub mod format_strings {
 ///
 /// # Safety
 ///
-/// The format string must be one of the ones in [`format_strings`], and
-/// the module name must be null-terminated.
+/// `format_string` must be one of the constants in [`format_strings`] other
+/// than [`format_strings::CONT`], and `module_name` must be null-terminated.
 ///
 /// [`_printk`]: srctree/include/linux/printk.h
 #[doc(hidden)]
@@ -108,8 +110,12 @@ pub unsafe fn call_printk(
     args: fmt::Arguments<'_>,
 ) {
     // `_printk` does not seem to fail in any path.
+    //
+    // SAFETY: By the function's safety contract, `format_string` is a valid
+    // null-terminated format string expecting `%s` and `%pA`, and `module_name`
+    // is null-terminated. `args` is a valid `fmt::Arguments<'_>` for `%pA`
+    // that remains alive for the duration of the `_printk` call.
     #[cfg(CONFIG_PRINTK)]
-    // SAFETY: TODO.
     unsafe {
         bindings::_printk(
             format_string.as_ptr(),

---
base-commit: 21227ca9c49b3755414b4cfc8e492538d1dee0a4
change-id: 20261211-second-safety-todo-f80229c84a81

Best regards,
--  
Jessica Höck <thedirtypanda001@gmail.com>

