//! `workstation links` must fail, and link nothing, when it finds no clone of the repository.

use assert_cmd::Command;
use predicates::str::contains;

#[test]
fn links_outside_a_clone_fails_and_links_nothing() {
    let not_a_clone = tempfile::tempdir().unwrap();
    let home = tempfile::tempdir().unwrap();

    Command::cargo_bin("workstation")
        .unwrap()
        .current_dir(not_a_clone.path())
        .env("HOME", home.path())
        .env("DOTFILES_ROOT", not_a_clone.path())
        .args(["links", "--target"])
        .arg(home.path())
        .assert()
        .failure()
        .stderr(contains("No clone of the repository found"));

    assert_eq!(std::fs::read_dir(home.path()).unwrap().count(), 0);
}

#[test]
fn links_in_a_clone_still_links() {
    let root = std::path::Path::new(env!("CARGO_MANIFEST_DIR")).join("../..");
    let home = tempfile::tempdir().unwrap();

    Command::cargo_bin("workstation")
        .unwrap()
        .env("HOME", home.path())
        .env("DOTFILES_ROOT", &root)
        .args(["links", "--target"])
        .arg(home.path())
        .assert()
        .success();

    assert!(home.path().join(".bashrc").is_symlink());
}
