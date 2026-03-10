pluginManagement {
    repositories {
        google {
            content {
                includeGroupByRegex("com\\.android.*")
                includeGroupByRegex("com\\.google.*")
                includeGroupByRegex("androidx.*")
            }
        }
        mavenCentral()
        gradlePluginPortal()
    }
}
dependencyResolutionManagement {
    repositoriesMode.set(RepositoriesMode.FAIL_ON_PROJECT_REPOS)
    repositories {
        google()
        mavenCentral()
        maven(url = "https://mymavenrepo.com/repo/H3C7WNcfz87ggHB2OMRU/") {
            credentials {
                username = "myMavenRepo"
                password = "CredoPaySDK"
            }
        }
    }
}

rootProject.name = "BankNizwa Sample PosApp"
include(":app")
 