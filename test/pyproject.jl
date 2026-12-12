using TestItemRunner

@testitem "Generated packaging metadata preserves values and model artifacts" setup=[PythonServiceFixtures, PythonModelFixtures] begin
    using PythonServices
    import TOML

    fixtures = demo_models()
    for models in ((;), (; stanm=fixtures.stanm), (; jaxm=fixtures.jaxm), fixtures)
        document = service_document()
        title = "Quotes \" and \\ paths\nTabs\tUnicode λ\u0001\u2028"
        document["info"]["title"] = title
        document["info"]["version"] = "2.3.4"
        mktempdir() do dir
            python_service(document, dir; package="metadata_api", copyright="2026 Test Holder", models)
            path = joinpath(dir, "pyproject.toml")
            text = read(path, String)
            metadata = TOML.parse(text)
            project = metadata["project"]
            @test project["name"] == "metadata-api"
            @test project["version"] == "2.3.4"
            @test project["description"] == title
            @test project["license-files"] == ["LICENSE"]
            @test any(startswith("python-multipart>="), project["dependencies"])
            @test startswith(text, "# SPDX-License-Identifier: GPL-3.0-or-later\n")

            packaging = metadata["tool"]["setuptools"]
            @test packaging["package-data"]["metadata_api"] == ["openapi.json", "py.typed"]
            for package in packaging["packages"]
                @test isdir(joinpath(dir, split(package, '.')...))
            end
            for (name, model) in pairs(models)
                package = "metadata_api.runtime.$name"
                @test package in packaging["packages"]
                for (file, _) in model.files
                    endswith(file, ".py") && continue
                    @test file in packaging["package-data"][package]
                    @test isfile(joinpath(dir, split(package, '.')..., file))
                end
            end
        end
    end
end
