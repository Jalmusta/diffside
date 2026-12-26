import DiffsideCore
import AppKit
import SwiftUI

struct LineKey: Hashable {
  let old: Bool
  let number: Int
}

enum ReviewFilter: CaseIterable {
  case all, new, waiting, drafts

  var title: String {
    switch self {
    case .all: String(localized: "Все")
    case .new: String(localized: "Новые ответы")
    case .waiting: String(localized: "Жду ответа")
    case .drafts: String(localized: "Черновики")
    }
  }
}

struct ReviewDeletion {
  let thread: ReviewThread
  let message: ReviewMessage?
  var single: Bool { message != nil && thread.messages.count > 1 }
  var title: String {
    if !thread.published { return String(localized: "Удалить черновик?") }
    return single ? String(localized: "Удалить комментарий?") : String(localized: "Удалить обсуждение?")
  }
  var detail: String {
    let subject = String(((message ?? thread.messages.first)?.body ?? "").prefix(120))
    let scope =
      single
      ? String(localized: "Остальные сообщения останутся в обсуждении.")
      : (thread.messages.count > 1
        ? String(localized: "Будут удалены все сообщения в обсуждении (\(thread.messages.count)).")
        : String(localized: "Сообщение будет удалено."))
    return String(localized: "\(thread.anchor.label)\n«\(subject)»\n\n\(scope) Отменить удаление нельзя.")
  }
  var action: ReviewStore.Action {
    if single, let message { return .deleteMessage(message.id) }
    return thread.published ? .deleteThread : .discard
  }
}

@MainActor
@Observable
final class Discussions {
  var reviewer: ReviewerProfile?
  @ObservationIgnored var inBackground = false
  var visible = false
  var selected: String?
  private(set) var inline = false
  private var collapsed = [String: Bool]()
  var panelThread: ReviewThread? { inline ? nil : active }
  var panelAnchor: ReviewAnchor? { inline ? nil : composing }
  var inlineAnchor: ReviewAnchor? { inline ? composing ?? active?.anchor : nil }
  var composing: ReviewAnchor?
  var editing = false
  var text = "" {
    didSet {
      guard !restoring else { return }
      autosave?.cancel()
      if !hasText {
        if let editingID { removeDraft(editingID) }
        return
      }
      autosave = Task { [weak self] in
        do { try await Task.sleep(for: .milliseconds(300)) } catch { return }
        _ = self?.flushDraft()
      }
    }
  }
  var notice: String?
  var error: String?
  var showClosed = false
  var showGuide = false
  var deletion: ReviewDeletion?
  private(set) var scope: DiscussionScope?
  private(set) var review: Discussion?
  private(set) var unread = Set<String>()
  @ObservationIgnored private var db: ReviewStore?
  @ObservationIgnored private var version: String?
  @ObservationIgnored private var autosave: Task<Void, Never>?
  @ObservationIgnored private var restoring = false
  var owner = UUID()
  private(set) var editingID: String?
  private(set) var savedDrafts = [EditorDraft]()
  var otherDrafts: [EditorDraft] { savedDrafts.filter { $0.id != editingID } }
  var filter: ReviewFilter = .all
  var hoveredAnchor: ReviewAnchor?
  var focusedThread: String?
  var filteredThreads: [ReviewThread] {
    if showClosed { return threads.filter(\.resolved) }
    return threads.filter { thread in
      guard !thread.resolved else { return false }
      switch filter {
      case .all: return thread.published
      case .waiting: return thread.needsReply
      case .new: return unread.contains(thread.id)
      case .drafts: return !thread.published
      }
    }
  }
  private(set) var unreadPaths = Set<String>()

  @discardableResult
  func flushDraft(parked: Bool = false) -> Bool {
    autosave?.cancel()
    guard hasText else { return true }
    guard let scope, let anchor = composing ?? active?.anchor else { return false }
    let item = EditorDraft(
      id: editingID ?? UUID().uuidString, owner: parked ? UUID() : owner, scope: scope,
      anchor: anchor, thread: selected, editing: editing, text: text, date: Date(),
      snapshot: draftImage)
    do {
      try store().saveDraft(item)
      editingID = item.id
      savedDrafts.removeAll { $0.id == item.id }
      savedDrafts.insert(item, at: 0)
      return true
    } catch {
      self.error = String(localized: "Не удалось сохранить черновик. \(error.localizedDescription)")
      visible = true
      return false
    }
  }

  func removeDraft(_ id: String) {
    do {
      try store().removeDraft(id)
      savedDrafts.removeAll { $0.id == id }
      if id == editingID { editingID = nil }
    } catch { self.error = error.localizedDescription }
  }

  func parkDraft() {
    guard hasText, flushDraft(parked: true) else { return }
    editingID = nil
    reset()
    filter = .drafts
    showClosed = false
    notice = String(localized: "Ответ сохранён в черновиках.")
    visible = true
  }

  func restoreDraft(_ item: EditorDraft) {
    guard !hasText, item.scope == scope else { return }
    reset()
    editingID = item.id
    draftImage = item.snapshot
    if let t = threads.first(where: {
      $0.id == item.thread && !$0.resolved && $0.anchor == item.anchor
        && $0.published != item.editing
    }) {
      selected = t.id
      editing = item.editing
      collapsed[t.id] = false
    } else {
      composing = item.anchor
    }
    restoring = true
    text = item.text
    restoring = false
    visible = true
    notice =
      item.thread != nil && selected == nil
      ? String(localized: "Обсуждение недоступно. Ответ восстановлен как отдельный черновик.")
      : String(localized: "Черновик восстановлен. Его видите только вы.")
  }

  func snapshot(for id: String) -> Data? { try? store().snapshot(for: id) }

  private func updateUnreadPaths() {
    let paths = Set(threads.filter { unread.contains($0.id) }.map { $0.anchor.path })
    if unreadPaths != paths { unreadPaths = paths }
  }

  func foldAll(_ folded: Bool) {
    for thread in threads where !(inline && selected == thread.id) {
      collapsed[thread.id] = folded
    }
  }

  private func markRead(_ thread: ReviewThread) {
    do {
      try store().markRead(thread)
      unread.remove(thread.id)
      updateUnreadPaths()
    } catch { self.error = error.localizedDescription }
  }

  var threads: [ReviewThread] { review?.threads ?? [] }
  var active: ReviewThread? { threads.first { $0.id == selected } }
  var drafts: Int { threads.filter { !$0.published }.count }
  var openCount: Int { threads.filter { $0.published && !$0.resolved }.count }
  var hasUnsentText: Bool { hasText }
  var hasText: Bool { !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

  #if UI_TEST
    let location: URL
    init(testLocation: URL? = nil) {
      location =
        testLocation ?? ProcessInfo.processInfo.environment["DIFFSIDE_TEST_DB"].map {
          URL(fileURLWithPath: $0)
        }
        ?? Bundle.main.bundleURL.deletingLastPathComponent()
        .appendingPathComponent("review-tests-\(UUID().uuidString)/Reviews.sqlite3")
    }
  #else
    let location = ReviewStore.location
  #endif

  private func store() throws -> ReviewStore {
    if let db { return db }
    let connection = try ReviewStore(url: location)
    db = connection
    return connection
  }

  func navigation(_ url: URL) throws -> ReviewTarget? {
    guard url.scheme == ReviewTarget.scheme, url.host == "show",
      let token = UUID(uuidString: url.lastPathComponent)
    else { return nil }
    return try store().consume(token.uuidString)
  }

  func clean(now: Date) {
    do {
      try store().clean(now: now)
      if scope != nil { try reload() }
    } catch { self.error = error.localizedDescription }
  }

  func attach(_ next: DiscussionScope) {
    let changed = next != scope
    if changed {
      guard flushDraft() else { return }
      editingID = nil
      reset()
      collapsed.removeAll()
      scope = next
      review = nil
      unread = []
      unreadPaths = []
      showClosed = false
      filter = .all
      focusedThread = nil
      hoveredAnchor = nil
    }
    do {
      try reload()
      if changed, let draft = savedDrafts.first(where: { $0.owner == owner }) {
        restoreDraft(draft)
      }
    } catch { self.error = error.localizedDescription }
  }

  func sync() {
    guard let db, scope != nil else { return }
    do {
      if try db.dataVersion() != version { try reload() }
    } catch { self.error = error.localizedDescription }
  }

  private func reload() throws {
    guard let scope else { return }
    let db = try store()
    // Sample before the read so an intervening commit will cause another poll.
    let stamp = try db.dataVersion()
    let fresh = try db.discussion(scope)
    let prior = active
    if fresh != review { review = fresh }
    let drafts = try db.drafts(in: scope)
    if savedDrafts != drafts { savedDrafts = drafts }
    let receipts = try fresh.map { try db.readMessages(in: $0.id) } ?? [:]
    var next = Set<String>()
    for t in threads where t.published && !t.resolved && t.messages.last?.author == .agent {
      guard receipts[t.id] != t.messages.last?.id else { continue }
      if !inBackground && (visible || inline) && selected == t.id {
        try db.markRead(t)
      } else {
        next.insert(t.id)
      }
    }
    if unread != next { unread = next }
    updateUnreadPaths()
    if selected != nil && active == nil {
      if hasText, let prior {
        composing = prior.anchor
        selected = nil
        editing = false
        inline = false
        visible = true
        notice = String(localized: "Обсуждение удалено. Ответ остался в черновиках.")
        _ = flushDraft()
      } else {
        reset()
      }
    }
    version = stamp
    error = nil
  }

  private func perform(_ action: (ReviewStore) throws -> Void) {
    do {
      try action(store())
      try reload()
    } catch {
      try? reload()
      visible = true
      self.error = error.localizedDescription
    }
  }

  func isCollapsed(_ thread: ReviewThread) -> Bool {
    collapsed[thread.id] ?? thread.resolved
  }

  func toggle(_ thread: ReviewThread) {
    if selected == thread.id && inline {
      guard !hasText else {
        protectText()
        return
      }
      reset()
    }
    collapsed[thread.id] = !isCollapsed(thread)
    markRead(thread)
  }

  fileprivate func protectText() {
    visible = true
    error = String(localized: "Сначала сохраните черновик или нажмите «Отмена».")
  }

  func start(_ anchor: ReviewAnchor) {
    if composing == anchor {
      if !inline { visible = true }
      return
    }
    guard !hasText else {
      protectText()
      return
    }
    reset()
    composing = anchor
    inline = anchor.line != nil
    if !inline { visible = true }
  }

  func reset() {
    text = ""
    composing = nil
    draftImage = nil
    selected = nil
    focusedThread = nil
    editing = false
    inline = false
    notice = nil
    error = nil
  }

  func show(_ thread: ReviewThread, inPlace: Bool = false) {
    guard !hasText || selected == thread.id else {
      protectText()
      return
    }
    if selected != thread.id {
      reset()
      selected = thread.id
    }
    inline = inPlace
    if !inPlace { visible = true }
    collapsed[thread.id] = false
    focusedThread = thread.id
    markRead(thread)
  }

  func focusCode(_ thread: ReviewThread) {
    guard !hasText, !editing else { return }
    reset()
    focusedThread = thread.id
    collapsed[thread.id] = false
    markRead(thread)
  }

  func editDraft(_ thread: ReviewThread, inPlace: Bool = false) {
    guard !thread.published && !hasText else {
      protectText()
      return
    }
    show(thread, inPlace: inPlace)
    text = thread.messages.first?.body ?? ""
    editing = true
  }

  // The text should remain reachable when the user changes files, context or filters.
  func checkEditor(in patch: Patch, version: String?) {
    guard let anchor = inlineAnchor else { return }
    guard anchor.version == version && anchor.matchedSpan(in: patch) != nil else {
      if hasText {
        inline = false
        visible = true
      } else {
        reset()
      }
      return
    }
  }

  var draftImage: Data?
  func save(asDraft: Bool = false) {
    guard let scope, let anchor = composing, hasText else { return }
    perform { db in
      try db.create(
        in: scope, anchor: anchor, body: text, published: !asDraft,
        draftID: editingID, snapshot: draftImage)
      editingID = nil
      reset()
      showClosed = false
      filter = asDraft ? .drafts : .all
    }
  }

  func apply(_ action: ReviewStore.Action, to thread: ReviewThread) {
    guard let review else { return }
    if selected == thread.id && hasText {
      switch action {
      case .reply, .edit: break
      default:
        protectText()
        return
      }
    }
    perform { db in
      try db.change(
        thread, in: review.id, action: action, draftID: selected == thread.id ? editingID : nil)
      if selected == thread.id {
        editingID = nil
        text = ""
        editing = false
        if inline { reset() }
      }
      switch action {
      case .publish, .reply: filter = .all
      case .resolve(let closed):
        collapsed[thread.id] = closed
        unread.remove(thread.id)
        if selected == thread.id { selected = nil }
        showClosed = !closed
      case .deleteMessage:
        unread.remove(thread.id)
      case .deleteThread, .discard:
        if selected == thread.id { selected = nil }
        collapsed.removeValue(forKey: thread.id)
      default: break
      }
    }
  }

  func markers(version: String?) -> [LineKey: ReviewThread] {
    guard let version else { return [:] }
    var items = [LineKey: ReviewThread]()
    for t in threads.reversed() where t.anchor.version == version {
      if let n = t.anchor.line {
        let key = LineKey(old: t.anchor.side == .old, number: n)
        if items[key] == nil || !t.resolved { items[key] = t }
      }
    }
    return items
  }
}

extension Review {
  func startKeyboardRegion() {
    beginImageComment()
    if picture.placing { picture.move(0, resizing: false, step: 0) }
  }

  func beginImageComment() {
    guard !busy, pending == nil, picture.pair?.new != nil else { return }
    guard !discussions.hasText else {
      discussions.protectText()
      return
    }
    discussions.reset()
    picture.hidePins = false
    picture.placing = true
  }

  func newComment(_ span: LineSpan? = nil, extending: Bool = false, at point: ImagePoint? = nil) {
    guard let current, let diff, let version = currentVersion, !busy, pending == nil else { return }
    if let point {
      guard span == nil, let new = picture.pair?.new, point.belongs(to: new) else { return }
    }
    picture.placing = false
    let anchor = ReviewAnchor.make(
      file: current, diff: diff, version: version, span: span, imagePoint: point)
    if extending, let existing = discussions.composing, existing.version == version,
      existing.side == anchor.side
    {
      discussions.composing = anchor
    } else {
      discussions.start(anchor)
      if discussions.composing == anchor, hasPicture {
        discussions.draftImage = (picture.pair?.new ?? picture.pair?.old)?.reviewSnapshot()
        if point != nil { revealImagePoint() }
      }
    }
  }

  func nextReply() {
    guard !discussions.hasText,
      let next = discussions.threads.last(where: { discussions.unread.contains($0.id) })
    else { return }
    discussions.showClosed = false
    discussions.filter = .all
    discussions.visible = true
    openThread(next)
  }

  func openThread(_ thread: ReviewThread) {
    picture.placing = false
    discussions.show(thread)
    guard discussions.selected == thread.id, !busy,
      let index = files.firstIndex(where: { $0.path == thread.anchor.path })
    else { return }
    if index == selection && pending == nil && selectedFolder == nil {
      jumpToComment(thread.anchor)
    } else {
      select(index)
    }
  }

  func jumpToComment(_ anchor: ReviewAnchor) {
    if anchor.imagePoint != nil {
      picture.hidePins = false
      revealImagePoint()
      return
    }
    guard anchor.line != nil, anchor.version == currentVersion, pending == nil else { return }
    guard anchor.path == current?.path else { return }
    if let thread = discussions.active, thread.anchor == anchor,
      anchor.matchedSpan(in: patch) != nil
    {
      if discussions.hasText {
        discussions.show(thread, inPlace: true)
      } else {
        discussions.focusCode(thread)
      }
    }
    let expected = revision
    let focused = discussions.focusedThread
    Task { @MainActor [weak self] in
      await Task.yield()
      guard let self, revision == expected, discussions.focusedThread == focused,
        let canvas = navigator.canvas, let scroll = canvas.enclosingScrollView as? CodeScroll
      else { return }
      scroll.layoutSubtreeIfNeeded()
      if !canvas.showComment(anchor) {
        discussions.notice =
          String(localized: "Строка изменилась или скрыта. Нажмите ⌘R или увеличьте число строк вокруг изменений в меню «…».")
      }
    }
  }

  func revealImagePoint() {
    guard imageMode == .wipe, let pair = picture.pair, pair.both, let new = pair.new,
      let anchor = discussions.panelAnchor ?? discussions.panelThread?.anchor,
      matchesCurrentImage(anchor), let point = anchor.imagePoint,
      let position = new.position(
        of: point, in: CGSize(width: new.image.width, height: new.image.height))
    else { return }
    let fraction = position.x / CGFloat(pair.width)
    if fraction < dividerPosition + 0.04 { dividerPosition = max(0, fraction - 0.07) }
  }
}
