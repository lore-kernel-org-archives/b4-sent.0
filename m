From: Peder Bergan <peder.bergan@gmail.com>
Date: Thu, 10 Dec 2026 21:20:45 +0100
Subject: [PATCH] rust_binder: Remove two allocation lock acquisitions per
 delivery
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261210-research-binder-delivery-allocation-v1-1-7e61f3dcdd88@gmail.com>
X-B4-Tracking: v=1; b=H4sIAJwJG2sC/zWOyw6CQAxFf4V0bSMzEBb+inExjyI1OJh2JBjCv
 zv4WJ7m9ty7gpIwKZyqFYRmVp5SAXOoIAwuXQk5FgZb285YU6OQkpMwoOcUSTDSyDPJC904TsH
 l8o+tjdQ0xri266GYHkI9L5+W8+XL+vQ3CnlX7wnvlNCLS2HYTz/3v+tYpgjeWQMmWjJs2xt2/
 8L5uAAAAA==
X-Change-ID: 20261210-research-binder-delivery-allocation-42de3311a46f
To: Alice Ryhl <aliceryhl@google.com>, Carlos Llamas <cmllamas@google.com>, 
 Greg Kroah-Hartman <gregkh@linuxfoundation.org>
Cc: =?utf-8?q?Arve_Hj=C3=B8nnev=C3=A5g?= <arve@android.com>, 
 Todd Kjos <tkjos@android.com>, Christian Brauner <brauner@kernel.org>, 
 rust-for-linux@vger.kernel.org, linux-kernel@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796934047; l=8217;
 i=peder.bergan@gmail.com; s=kernel-contributions; h=from:subject:message-id;
 bh=eyU2NAwOAk6k9zrBRHTZ4dL2mONSFAfFc7RbAR37jHA=;
 b=PD8m81dE8hgnvvbu7U7GTyRU83rhom39XXfQom/5kJ+713fnEE3HRZvk1cuPOdZHrhRKBTeqR
 IGv+AL5q5sfB96WRETbNa1fgm8cgT+hZd14XJtd2ZnaNMVoU4kpEanw
X-Developer-Key: i=peder.bergan@gmail.com; a=ed25519;
 pk=39790pn1YZCulHBoUG1uiQI1Hm01EvhBEa2zVrS/yN0=
X-Endpoint-Received: by B4 Relay for peder.bergan@gmail.com/kernel-contributions with auth_id=1395
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Transaction::do_work() takes the allocation out of the transaction to
translate file descriptors, then puts it back under the lock. After
writing the transaction metadata to userspace, it takes the allocation
out again to commit the descriptors and hand the buffer to the receiver.

Keep the allocation local across the userspace write. Put it back only
if the write fails, so the transaction still owns the buffer when it
reports the failure. This reduces the allocation lock acquisitions from
three to one for each successfully delivered request or reply.

Use the allocation's buffer address directly and remove the duplicate
data_address field from Transaction.

Signed-off-by: Peder Bergan <peder.bergan@gmail.com>
---
OpenAI Codex assisted with coding and testing.
---
 drivers/android/binder/transaction.rs | 102 ++++++++++++++++------------------
 1 file changed, 47 insertions(+), 55 deletions(-)

diff --git a/drivers/android/binder/transaction.rs b/drivers/android/binder/transaction.rs
index ba26e2b246ee7c..f95b2a9c94263c 100644
--- a/drivers/android/binder/transaction.rs
+++ b/drivers/android/binder/transaction.rs
@@ -344,7 +344,6 @@ pub(crate) struct Transaction {
     pub(crate) flags: TransactionFlags,
     data_size: usize,
     offsets_size: usize,
-    data_address: usize,
     sender_euid: Kuid,
     txn_security_ctx_off: Option<usize>,
     start_time: Instant<Monotonic>,
@@ -384,7 +383,6 @@ pub(crate) fn new(
         }
         let target_node = node_ref.node.clone();
         alloc.set_info_target_node(node_ref);
-        let data_address = alloc.ptr;
 
         Ok(DTRWrap::arc_pin_init(pin_init!(Transaction {
             debug_id: info.debug_id,
@@ -397,7 +395,6 @@ pub(crate) fn new(
             flags: info.flags,
             data_size: info.data_size,
             offsets_size: info.offsets_size,
-            data_address,
             allocation <- kernel::new_spinlock!(Some(alloc.success()), "Transaction::new"),
             is_outstanding: Atomic::new(false),
             txn_security_ctx_off,
@@ -427,7 +424,6 @@ pub(crate) fn new_reply(
             flags: info.flags,
             data_size: info.data_size,
             offsets_size: info.offsets_size,
-            data_address: alloc.ptr,
             allocation <- kernel::new_spinlock!(Some(alloc.success()), "Transaction::new"),
             is_outstanding: Atomic::new(false),
             txn_security_ctx_off: None,
@@ -626,53 +622,13 @@ pub(crate) fn can_replace(&self, old: &Transaction) -> bool {
         self.code == old.code && self.flags == old.flags && target_node_match
     }
 
-    fn prepare_file_list(&self) -> Result<TranslatedFds> {
+    fn take_allocation(&self) -> Result<(Allocation, TranslatedFds)> {
         let mut alloc = self.allocation.lock().take().ok_or(ESRCH)?;
-
-        match alloc.translate_fds() {
-            Ok(translated) => {
-                *self.allocation.lock() = Some(alloc);
-                Ok(translated)
-            }
-            Err(err) => {
-                // Free the allocation eagerly.
-                drop(alloc);
-                Err(err)
-            }
-        }
+        let files = alloc.translate_fds()?;
+        Ok((alloc, files))
     }
-}
-
-impl DeliverToRead for Transaction {
-    fn do_work(
-        self: DArc<Self>,
-        thread: &Thread,
-        writer: &mut BinderReturnWriter<'_>,
-    ) -> Result<bool> {
-        let send_failed_reply = ScopeGuard::new(|| {
-            if self.target_node.is_some() && !self.flags.is_oneway() {
-                let reply = Err(BR_FAILED_REPLY);
-                self.from.deliver_reply(reply, &self, None);
-            }
-            self.drop_outstanding_txn();
-        });
-
-        let files = if let Ok(list) = self.prepare_file_list() {
-            list
-        } else {
-            // On failure to process the list, we send a reply back to the sender and ignore the
-            // transaction on the recipient.
-            binder_debug!(
-                FailedTransaction,
-                "transaction {} to {} failed, fd fixups failed, size {}-{}",
-                self.debug_id,
-                self.to.task.pid(),
-                self.data_size,
-                self.offsets_size
-            );
-            return Ok(true);
-        };
 
+    fn write_to_user(&self, writer: &mut BinderReturnWriter<'_>, data_address: usize) -> Result {
         let mut tr_sec = BinderTransactionDataSecctx::default();
         let tr = tr_sec.tr_data();
         if let Some(target_node) = &self.target_node {
@@ -683,11 +639,11 @@ fn do_work(
         tr.code = self.code;
         tr.flags = u32::from(self.flags);
         tr.data_size = self.data_size as uapi::binder_size_t;
-        tr.data.ptr.buffer = self.data_address as uapi::binder_uintptr_t;
+        tr.data.ptr.buffer = data_address as uapi::binder_uintptr_t;
         tr.offsets_size = self.offsets_size as uapi::binder_size_t;
         if tr.offsets_size > 0 {
             tr.data.ptr.offsets =
-                (self.data_address + ptr_align(self.data_size).unwrap()) as uapi::binder_uintptr_t;
+                (data_address + ptr_align(self.data_size).unwrap()) as uapi::binder_uintptr_t;
         }
         tr.sender_euid = self.sender_euid.into_uid_in_current_ns();
         tr.sender_pid = 0;
@@ -706,13 +662,49 @@ fn do_work(
         // Write the transaction code and data to the user buffer.
         writer.write_code(code)?;
         if let Some(off) = self.txn_security_ctx_off {
-            tr_sec.secctx = (self.data_address + off) as u64;
-            writer.write_payload(&tr_sec)?;
+            tr_sec.secctx = (data_address + off) as u64;
+            writer.write_payload(&tr_sec)
         } else {
-            writer.write_payload(&*tr)?;
+            writer.write_payload(&*tr)
         }
+    }
+}
 
-        let mut alloc = self.allocation.lock().take().ok_or(ESRCH)?;
+impl DeliverToRead for Transaction {
+    fn do_work(
+        self: DArc<Self>,
+        thread: &Thread,
+        writer: &mut BinderReturnWriter<'_>,
+    ) -> Result<bool> {
+        let send_failed_reply = ScopeGuard::new(|| {
+            if self.target_node.is_some() && !self.flags.is_oneway() {
+                let reply = Err(BR_FAILED_REPLY);
+                self.from.deliver_reply(reply, &self, None);
+            }
+            self.drop_outstanding_txn();
+        });
+
+        let (mut alloc, files) = if let Ok(prepared) = self.take_allocation() {
+            prepared
+        } else {
+            // On failure to process the list, we send a reply back to the sender and ignore the
+            // transaction on the recipient.
+            binder_debug!(
+                FailedTransaction,
+                "transaction {} to {} failed, fd fixups failed, size {}-{}",
+                self.debug_id,
+                self.to.task.pid(),
+                self.data_size,
+                self.offsets_size
+            );
+            return Ok(true);
+        };
+
+        if let Err(err) = self.write_to_user(writer, alloc.ptr) {
+            // A failed userspace write leaves the transaction responsible for the allocation.
+            *self.allocation.lock() = Some(alloc);
+            return Err(err);
+        }
 
         // Dismiss the completion of transaction with a failure. No failure paths are allowed from
         // here on out.
@@ -731,7 +723,7 @@ fn do_work(
 
         // When this is not a reply and not a oneway transaction, update `current_transaction`. If
         // it's a reply, `current_transaction` has already been updated appropriately.
-        if self.target_node.is_some() && tr_sec.transaction_data.flags & TF_ONE_WAY == 0 {
+        if self.target_node.is_some() && !self.flags.is_oneway() {
             thread.set_current_transaction(self);
         }
 

---
base-commit: d8a224506c16f8b1f3ccb01c8608d94a7fb65da1
change-id: 20261210-research-binder-delivery-allocation-42de3311a46f

Best regards,
--  
Peder Bergan <peder.bergan@gmail.com>

