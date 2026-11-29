From: Peder Bergan <peder.bergan@gmail.com>
Date: Sun, 29 Nov 2026 19:49:07 +0100
Subject: [PATCH v2] rust_binder: Reuse the free-index node in the range
 allocator
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261129-perf-binder-range-allocator-v2-1-dfb801051c61@gmail.com>
X-B4-Tracking: v=1; b=H4sIAKJzDGsC/42Oyw6CMBBFf4V07agtb1f+h2FR2gHGQCEtEgzh3
 21xbeLyzNw5czfm0BI6dos2ZnEhR6PxIE4RU500LQJpz0xcRca5yGBC20BNRqMFewRk349KzqO
 FpojjUstcJzpj3jBZbGg97I/qy+5VP1HNQRkStXQItfeoLowCXn7IfR0LAzkFBtc5HHfk/OJ9d
 F94ePJfzYUDh1yXIkmLVOdxem8HSf1ZjQOr9n3/AM4LkV0VAQAA
X-Change-ID: 20261126-perf-binder-range-allocator-f8339da7d4d6
To: Alice Ryhl <aliceryhl@google.com>, Carlos Llamas <cmllamas@google.com>, 
 Greg Kroah-Hartman <gregkh@linuxfoundation.org>
Cc: =?utf-8?q?Arve_Hj=C3=B8nnev=C3=A5g?= <arve@android.com>, 
 Todd Kjos <tkjos@android.com>, Christian Brauner <brauner@kernel.org>, 
 rust-for-linux@vger.kernel.org, linux-kernel@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1795978150; l=5881;
 i=peder.bergan@gmail.com; s=kernel-contributions; h=from:subject:message-id;
 bh=w45B9cQw4zLnqSvbmHnxQROkJ2Hx4cbmCsSh3Z7Q+ZU=;
 b=mFMNF2ud2e5AU76HhZdToEyb8zFw+B4ghenveYSoBYzv6Ji8PtavSpC6UPuwrZK3pkU+gZwLs
 dXSNWkkWOlVCOZng++ervhe3H9m4nxYUpqzFF4K8j/5KLRv5OJsXc7o
X-Developer-Key: i=peder.bergan@gmail.com; a=ed25519;
 pk=39790pn1YZCulHBoUG1uiQI1Hm01EvhBEa2zVrS/yN0=
X-Endpoint-Received: by B4 Relay for peder.bergan@gmail.com/kernel-contributions with auth_id=1395
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A tree reservation prepares a spare free-index node so releasing the
buffer can reinsert the free range without allocating under the
process spinlock. When the allocator selects a range, it removes and
frees that range's existing free-index node.

Keep a mutable cursor at the selected free-index node and remove the
node through that cursor after finding the corresponding descriptor.
This avoids searching the free tree again to remove the same node.

Convert the detached node into an RBTreeNodeReservation and store it
with the buffer. The release path can initialize the key after
coalescing the range. This reduces preparation from three fresh node
allocations to two and avoids one free under the process spinlock
per successful tree reservation, for both exact fits and splits.

Reviewed-by: Alice Ryhl <aliceryhl@google.com>
Signed-off-by: Peder Bergan <peder.bergan@gmail.com>
---
Changes in v2:
- Run rustfmt on drivers/android/binder/range_alloc/tree.rs.
- Remove the selected free-index node through the mutable cursor (Alice).

v1: https://lore.kernel.org/rust-for-linux/20261126-perf-binder-range-allocator-v1-1-7d924585d735@gmail.com/

OpenAI Codex assisted with coding and testing.
---
 drivers/android/binder/range_alloc/tree.rs | 60 ++++++++++++------------------
 1 file changed, 24 insertions(+), 36 deletions(-)

diff --git a/drivers/android/binder/range_alloc/tree.rs b/drivers/android/binder/range_alloc/tree.rs
index f0cd46f223d56..ad2b42811a560 100644
--- a/drivers/android/binder/range_alloc/tree.rs
+++ b/drivers/android/binder/range_alloc/tree.rs
@@ -139,12 +139,6 @@ pub(crate) fn debug_print(&self, m: &SeqFile) -> Result {
         Ok(())
     }
 
-    fn find_best_match(&mut self, size: usize) -> Option<&mut Descriptor<T>> {
-        let free_cursor = self.free_tree.cursor_lower_bound(&(size, 0))?;
-        let ((_, offset), ()) = free_cursor.current();
-        self.tree.get_mut(offset)
-    }
-
     /// Try to reserve a new buffer, using the provided allocation if necessary.
     pub(crate) fn reserve_new(
         &mut self,
@@ -164,32 +158,34 @@ pub(crate) fn reserve_new(
             self.free_oneway_space
         };
 
-        let (found_size, found_off, tree_node, free_tree_node) = match self.find_best_match(size) {
-            None => {
+        let (cursor, desc) = self
+            .free_tree
+            .cursor_lower_bound_mut(&(size, 0))
+            .and_then(|cursor| {
+                let ((_, offset), ()) = cursor.current();
+                let desc = self.tree.get_mut(offset)?;
+                Some((cursor, desc))
+            })
+            .ok_or_else(|| {
                 pr_warn_ratelimited!("ENOSPC from range_alloc.reserve_new - size: {}\n", size);
-                return Err(ENOSPC);
-            }
-            Some(desc) => {
-                let found_size = desc.size;
-                let found_offset = desc.offset;
+                ENOSPC
+            })?;
+        let found_size = desc.size;
+        let found_off = desc.offset;
 
-                // In case we need to break up the descriptor
-                let new_desc = Descriptor::new(found_offset + size, found_size - size);
-                let (tree_node, free_tree_node, desc_node_res) = alloc.initialize(new_desc);
-
-                desc.state = Some((
-                    DescriptorState::new(is_oneway, debug_id, pid),
-                    desc_node_res,
-                ));
-                desc.size = size;
-
-                (found_size, found_offset, tree_node, free_tree_node)
-            }
-        };
+        // Keep the removed index node so releasing this buffer can restore a free range
+        // without allocating under the lock.
+        let free_node_res = cursor.remove_current().1.into_reservation();
+        desc.state = Some((
+            DescriptorState::new(is_oneway, debug_id, pid),
+            free_node_res,
+        ));
+        desc.size = size;
         self.free_oneway_space = new_oneway_space;
-        self.free_tree.remove(&(found_size, found_off));
 
         if found_size != size {
+            let remainder = Descriptor::new(found_off + size, found_size - size);
+            let (tree_node, free_tree_node) = alloc.initialize(remainder);
             self.tree.insert(tree_node);
             self.free_tree.insert(free_tree_node);
         }
@@ -430,35 +426,27 @@ fn try_change_state<F, Data>(&mut self, f: F) -> Result<Data>
 pub(crate) struct ReserveNewTreeAlloc<T> {
     tree_node_res: RBTreeNodeReservation<usize, Descriptor<T>>,
     free_tree_node_res: FreeNodeRes,
-    desc_node_res: FreeNodeRes,
 }
 
 impl<T> ReserveNewTreeAlloc<T> {
     pub(crate) fn try_new() -> Result<Self> {
         let tree_node_res = RBTreeNodeReservation::new(GFP_KERNEL)?;
         let free_tree_node_res = RBTreeNodeReservation::new(GFP_KERNEL)?;
-        let desc_node_res = RBTreeNodeReservation::new(GFP_KERNEL)?;
         Ok(Self {
             tree_node_res,
             free_tree_node_res,
-            desc_node_res,
         })
     }
 
     fn initialize(
         self,
         desc: Descriptor<T>,
-    ) -> (
-        RBTreeNode<usize, Descriptor<T>>,
-        RBTreeNode<FreeKey, ()>,
-        FreeNodeRes,
-    ) {
+    ) -> (RBTreeNode<usize, Descriptor<T>>, RBTreeNode<FreeKey, ()>) {
         let size = desc.size;
         let offset = desc.offset;
         (
             self.tree_node_res.into_node(offset, desc),
             self.free_tree_node_res.into_node((size, offset), ()),
-            self.desc_node_res,
         )
     }
 }

---
base-commit: 917fcbf033154a6c8d83cfa6c88f012b71eb37b2
change-id: 20261126-perf-binder-range-allocator-f8339da7d4d6

Best regards,
--  
Peder Bergan <peder.bergan@gmail.com>

