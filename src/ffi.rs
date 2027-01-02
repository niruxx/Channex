//! The objects QML sees. Their behavior is in the other modules.

use crate::backend::BackendRust;
use crate::catalog::CatalogRust;
use crate::downloads::DownloadsRust;
use crate::lists::{BoardsRust, BookmarksRust};
use crate::media::MediaLoaderRust;
use crate::reply::ReplyPosterRust;
use crate::thread::ThreadFeedRust;

#[cxx_qt::bridge]
pub mod ffi {
    unsafe extern "C++" {
        include!("cxx-qt-lib/qstring.h");
        type QString = cxx_qt_lib::QString;
        include!("cxx-qt-lib/qvariant.h");
        type QVariant = cxx_qt_lib::QVariant;

        include!("channex/cpp/convert.h");
        type RowModel;
        #[cxx_name = "variantFromJson"]
        fn variant_from_json(json: &QString) -> QVariant;
        #[cxx_name = "jsonFromVariant"]
        fn json_from_variant(value: &QVariant) -> QString;
        #[cxx_name = "newRowModel"]
        fn new_row_model() -> *mut RowModel;
        #[cxx_name = "deleteRowModel"]
        unsafe fn delete_row_model(model: *mut RowModel);
        #[cxx_name = "syncRows"]
        fn sync_rows(model: Pin<&mut RowModel>, json: &QString, reset: bool);
        #[cxx_name = "standardPath"]
        fn standard_path(location: i32) -> QString;
    }

    // Settings, sites, tags, the window's state, and everything else that
    // belongs to the app as a whole.
    #[auto_cxx_name]
    extern "RustQt" {
        #[qobject]
        #[qml_element]
        #[qml_singleton]
        #[qproperty(QVariant, settings)]
        #[qproperty(QVariant, sites)]
        #[qproperty(QString, download_dir)]
        #[qproperty(i32, bookmark_count)]
        #[qproperty(i32, unread_count)]
        #[qproperty(i32, active_downloads)]
        #[qproperty(QString, cache_usage)]
        #[qproperty(bool, checking_bookmarks)]
        #[qproperty(QString, start_notice)]
        type Backend = super::BackendRust;

        /// Changes one setting by its JSON name.
        #[qinvokable]
        fn set_setting(self: &Backend, key: &QString, value: &QVariant);

        #[qinvokable]
        fn detect_site(self: &Backend, address: &QString, serial: i32);
        #[qsignal]
        fn site_detected(self: Pin<&mut Backend>, serial: i32, result: QVariant);

        #[qinvokable]
        fn directory(self: &Backend) -> QVariant;
        #[qinvokable]
        fn add_directory_site(self: &Backend, address: &QString) -> QString;

        /// Adds a custom site from the form's fields. Returns `{id}` or
        /// `{error}`.
        #[qinvokable]
        fn add_site(self: &Backend, form: &QVariant) -> QVariant;
        #[qinvokable]
        fn remove_site(self: &Backend, id: &QString);
        #[qinvokable]
        fn set_board_hidden(self: &Backend, site: &QString, board: &QString, hidden: bool);

        /// A booru's saved tag searches (with a few to start from).
        #[qinvokable]
        fn tags(self: &Backend, site: &QString) -> QVariant;
        #[qinvokable]
        fn add_tag(self: &Backend, site: &QString, tag: &QString);
        #[qinvokable]
        fn remove_tag(self: &Backend, site: &QString, tag: &QString);

        /// `{site, board, thread}` for a thread address on a known site,
        /// else null.
        #[qinvokable]
        fn resolve_link(self: &Backend, text: &QString) -> QVariant;

        /// Toggles a bookmark from a catalog or bookmark row.
        #[qinvokable]
        fn remove_bookmark(self: &Backend, site: &QString, board: &QString, thread: &QString);
        /// Asks every bookmarked thread's site for new replies.
        #[qinvokable]
        fn check_bookmarks(self: Pin<&mut Backend>);

        #[qinvokable]
        fn window_state(self: &Backend) -> QVariant;
        #[qinvokable]
        fn save_window_state(self: &Backend, state: &QVariant);

        #[qinvokable]
        fn refresh_cache_usage(self: &Backend);
        #[qinvokable]
        fn clear_cache(self: &Backend);

        /// Why a video stopped, in words for its viewer.
        #[qinvokable]
        fn playback_error(self: &Backend, message: &QString, started: bool) -> QString;

        #[qsignal]
        fn cache_cleared(self: Pin<&mut Backend>);
        /// `failed`: how many threads couldn't be checked.
        #[qsignal]
        fn bookmarks_checked(self: Pin<&mut Backend>, failed: i32);
        /// A download job has nothing left to do.
        #[qsignal]
        fn job_finished(self: Pin<&mut Backend>, text: QString, folder: QString);
        /// A site's tags changed.
        #[qsignal]
        fn tags_changed(self: Pin<&mut Backend>);
    }

    // One site's boards, filtered, without the hidden ones.
    #[auto_cxx_name]
    extern "RustQt" {
        #[qobject]
        #[qml_element]
        #[qproperty(*mut RowModel, model, READ, CONSTANT)]
        #[qproperty(QString, site, READ, WRITE = set_site, NOTIFY)]
        #[qproperty(QString, filter, READ, WRITE = set_filter, NOTIFY)]
        #[qproperty(i32, total)]
        #[qproperty(bool, loading)]
        #[qproperty(QString, error)]
        type Boards = super::BoardsRust;

        fn set_site(self: Pin<&mut Boards>, site: QString);
        fn set_filter(self: Pin<&mut Boards>, filter: QString);
        /// Fetches the list again.
        #[qinvokable]
        fn reload(self: &Boards);
        /// A board's name, or an empty string.
        #[qinvokable]
        fn title_of(self: &Boards, site: &QString, board: &QString) -> QString;
    }

    #[auto_cxx_name]
    extern "RustQt" {
        #[qobject]
        #[qml_element]
        #[qproperty(*mut RowModel, model, READ, CONSTANT)]
        #[qproperty(QString, query, READ, WRITE = set_query, NOTIFY)]
        #[qproperty(QString, sort, READ, WRITE = set_sort, NOTIFY)]
        type Bookmarks = super::BookmarksRust;

        #[cxx_name = "setQuery"]
        fn set_query(self: Pin<&mut Bookmarks>, query: QString);
        #[cxx_name = "setSort"]
        fn set_sort(self: Pin<&mut Bookmarks>, sort: QString);
    }

    #[auto_cxx_name]
    extern "RustQt" {
        #[qobject]
        #[qml_element]
        #[qproperty(*mut RowModel, model, READ, CONSTANT)]
        #[qproperty(bool, any_finished)]
        type Downloads = super::DownloadsRust;

        #[qinvokable]
        fn retry(self: &Downloads, job: &QString);
        #[qinvokable]
        fn cancel(self: &Downloads, job: &QString);
        #[qinvokable]
        fn remove(self: &Downloads, job: &QString);
        #[qinvokable]
        fn clear_finished(self: &Downloads);
    }

    // A board's threads, or a booru's search results.
    #[auto_cxx_name]
    extern "RustQt" {
        #[qobject]
        #[qml_element]
        #[qproperty(*mut RowModel, model, READ, CONSTANT)]
        #[qproperty(QString, site)]
        #[qproperty(QString, board)]
        #[qproperty(bool, loading)]
        #[qproperty(QString, error)]
        #[qproperty(i32, total)]
        #[qproperty(QString, query, READ, WRITE = set_catalog_query, NOTIFY)]
        #[qproperty(QString, sort, READ, WRITE = set_catalog_sort, NOTIFY)]
        #[qproperty(i32, page)]
        #[qproperty(bool, has_next)]
        #[qproperty(QString, rating, READ, WRITE = set_rating, NOTIFY)]
        #[qproperty(QString, tag_type, READ, WRITE = set_tag_type, NOTIFY)]
        type Catalog = super::CatalogRust;

        /// Shows a board, starting over with this search.
        #[qinvokable]
        fn open(self: Pin<&mut Catalog>, site: &QString, board: &QString, query: &QString);
        /// Fetches again; boorus search for the current query and rating.
        #[qinvokable]
        fn refresh(self: Pin<&mut Catalog>);
        #[qinvokable]
        fn change_page(self: Pin<&mut Catalog>, direction: i32);
        #[qinvokable]
        fn toggle_bookmark(self: &Catalog, thread: &QString) -> bool;

        #[cxx_name = "setCatalogQuery"]
        fn set_catalog_query(self: Pin<&mut Catalog>, query: QString);
        #[cxx_name = "setCatalogSort"]
        fn set_catalog_sort(self: Pin<&mut Catalog>, sort: QString);
        fn set_rating(self: Pin<&mut Catalog>, rating: QString);
        fn set_tag_type(self: Pin<&mut Catalog>, tag_type: QString);

        /// A refresh failed; the old threads are still shown.
        #[qsignal]
        fn refresh_failed(self: Pin<&mut Catalog>, reason: QString);
    }

    // The open thread.
    #[auto_cxx_name]
    extern "RustQt" {
        #[qobject]
        #[qml_element]
        #[qproperty(*mut RowModel, model, READ, CONSTANT)]
        #[qproperty(QString, site)]
        #[qproperty(QString, board)]
        #[qproperty(QString, thread)]
        #[qproperty(bool, loading)]
        #[qproperty(QString, error)]
        #[qproperty(QString, title)]
        #[qproperty(QString, stats)]
        #[qproperty(i32, post_count)]
        #[qproperty(bool, closed)]
        #[qproperty(bool, archived)]
        #[qproperty(bool, bookmarked)]
        #[qproperty(QString, web_url)]
        #[qproperty(QVariant, files)]
        type ThreadFeed = super::ThreadFeedRust;

        #[qinvokable]
        fn open(self: Pin<&mut ThreadFeed>, site: &QString, board: &QString, thread: &QString);
        #[qinvokable]
        fn close(self: Pin<&mut ThreadFeed>);
        #[qinvokable]
        fn refresh(self: Pin<&mut ThreadFeed>);
        #[qinvokable]
        fn toggle_bookmark(self: &ThreadFeed) -> bool;
        /// Ids of the posts containing this text, in order.
        #[qinvokable]
        fn find(self: &ThreadFeed, text: &QString) -> QVariant;
        #[qinvokable]
        fn post_text(self: &ThreadFeed, post: &QString) -> QString;
        #[qinvokable]
        fn post_link(self: &ThreadFeed, post: &QString) -> QString;
        /// Where to report a post, or empty if the site has no such page.
        #[qinvokable]
        fn report_link(self: &ThreadFeed, post: &QString) -> QString;
        /// The folder this thread's files are saved to.
        #[qinvokable]
        fn folder(self: &ThreadFeed) -> QString;
        /// Downloads files (`[{url, name}]`) into the thread's folder.
        #[qinvokable]
        fn download(self: &ThreadFeed, files: &QVariant);

        /// The thread was fetched; `added` is how many posts are new since
        /// the last time, or -1 the first time.
        #[qsignal]
        fn loaded(self: Pin<&mut ThreadFeed>, added: i32);
        #[qsignal]
        fn refresh_failed(self: Pin<&mut ThreadFeed>, reason: QString);
    }

    // One full-size image or GIF for the viewer, held in memory.
    #[auto_cxx_name]
    extern "RustQt" {
        #[qobject]
        #[qml_element]
        #[qproperty(QString, url, READ, WRITE = set_media_url, NOTIFY)]
        #[qproperty(bool, animated)]
        #[qproperty(bool, loading)]
        #[qproperty(QString, source)]
        #[qproperty(QString, error)]
        type MediaLoader = super::MediaLoaderRust;

        #[cxx_name = "setMediaUrl"]
        fn set_media_url(self: Pin<&mut MediaLoader>, url: QString);
        #[qinvokable]
        fn retry(self: Pin<&mut MediaLoader>);
    }

    // Replies to sites that take them through their API.
    #[auto_cxx_name]
    extern "RustQt" {
        #[qobject]
        #[qml_element]
        #[qproperty(QString, captcha)]
        #[qproperty(bool, captcha_loading)]
        #[qproperty(bool, posting)]
        type ReplyPoster = super::ReplyPosterRust;

        #[qinvokable]
        fn load_captcha(self: Pin<&mut ReplyPoster>, site: &QString, board: &QString);
        /// `reply`: `{site, board, thread, message, name, options, captcha}`
        #[qinvokable]
        fn post(self: Pin<&mut ReplyPoster>, reply: &QVariant);
        #[qsignal]
        fn posted(self: Pin<&mut ReplyPoster>, post: QString);
        #[qsignal]
        fn failed(self: Pin<&mut ReplyPoster>, reason: QString);
    }

    impl cxx_qt::Threading for Backend {}
    impl cxx_qt::Threading for Boards {}
    impl cxx_qt::Threading for Bookmarks {}
    impl cxx_qt::Threading for Downloads {}
    impl cxx_qt::Threading for Catalog {}
    impl cxx_qt::Threading for ThreadFeed {}
    impl cxx_qt::Threading for MediaLoader {}
    impl cxx_qt::Threading for ReplyPoster {}

    impl cxx_qt::Initialize for Backend {}
    impl cxx_qt::Initialize for Boards {}
    impl cxx_qt::Initialize for Bookmarks {}
    impl cxx_qt::Initialize for Downloads {}
    impl cxx_qt::Initialize for Catalog {}
    impl cxx_qt::Initialize for ThreadFeed {}
}
