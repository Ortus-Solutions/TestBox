/**
 * This tests the CoverageService functionality in TestBox.
 */
component extends="testbox.system.BaseSpec" {

	function run(){
		describe( "CoverageService", function(){
			it( "can init", function(){
				expect( new system.coverage.CoverageService() ).toBeComponent();
			} );
			it( "will read options", function(){
				var model = new system.coverage.CoverageService( {} );
				// debug( model.getCoverageOptions() );

				expect( model.getCoverageOptions() )
					.toHaveKey( "blacklist" )
					.toHaveKey( "whitelist" )
					.toHaveKey( "browser" )
					.toHaveKey( "sonarqube" );

				// Coverage is opt-in: omitting `enabled` never turns it on, even when a
				// coverage provider (BoxLang profiler / FusionReactor) is available.
				expect( model.getCoverageEnabled() ).toBeFalse( "coverage stays off unless explicitly enabled" );
			} );
			describe( "un-enabled coverage", function(){
				beforeEach( function(){
					if ( structKeyExists( variables, "model" ) ) {
						structDelete( variables, "model" );
					}
					variables.model         = prepareMock( new system.coverage.CoverageService( { "enabled" : false } ) );
					variables.mockGenerator = createEmptyMock( "system.coverage.data.CoverageGenerator" );
					model.$( "loadCoverageGenerator", mockGenerator );
					mockGenerator.$( "generateData" );
				} );
				it( "beginCapture - will not generate coverage unless enabled", function(){
					variables.model.beginCapture();
					expect( mockGenerator.$never( "generateData" ) ).toBeTrue();
				} );
				it( "endCapture - will not generate coverage unless enabled", function(){
					variables.model.endCapture();
					expect( mockGenerator.$never( "generateData" ) ).toBeTrue();
				} );
			} );

			it( "applies defaults when optional coverage settings are omitted", function(){
				var options = new system.coverage.CoverageService( { "enabled" : false } ).getCoverageOptions();

				expect( options.browser.outputDir ).toBe( "" );
				expect( options.coverageTresholds ).toBe( { "good" : 85, "bad" : 50 } );
				expect( options.sonarQube.XMLOutputPath ).toBe( "" );
				expect( options.cobertura.XMLOutputPath ).toBe( "" );
				expect( options.lcov.outputPath ).toBe( "" );
				expect( options.isBatched ).toBeFalse();
				expect( options.generator ).toBe( "" );
			} );

			it( "gives a named generator the coverage options", function(){
				var model = new system.coverage.CoverageService( {
					"enabled"   : true,
					"generator" : "tests.resources.coverage.OptionsGenerator",
					"mapping"   : "/app"
				} );

				expect( model.getCoverageGenerator().getGivenOptions().mapping ).toBe( "/app" );
			} );

			it( "makes stats for a provider that reports no compile errors", function(){
				var data = queryNew(
					"filePath,relativeFilePath,filePathHash,numLines,numCoveredLines,numExecutableLines,percCoverage",
					"varchar,varchar,varchar,integer,integer,integer,double"
				);
				queryAddRow( data );
				querySetCell( data, "filePath", "/src/A.cfc" );
				querySetCell( data, "relativeFilePath", "/A.cfc" );
				querySetCell( data, "filePathHash", "a" );
				querySetCell( data, "numLines", 4 );
				querySetCell( data, "numCoveredLines", 1 );
				querySetCell( data, "numExecutableLines", 2 );
				querySetCell( data, "percCoverage", 0.5 );

				var stats = new system.coverage.stats.CoverageStats().generateStats( data );

				expect( stats.totalCoveredLines ).toBe( 1 );
				expect( stats.qryFilesBestCoverage.compileError ).toBe( "" );
			} );

			it( "loads the generator named by the generator option", function(){
				var model = new system.coverage.CoverageService( {
					"enabled"   : true,
					"generator" : "system.coverage.data.CoverageGenerator"
				} );

				expect( model.getCoverageGenerator() ).toBeInstanceOf( "system.coverage.data.CoverageGenerator" );
				// The abstract generator cannot capture, so coverage turns itself off
				expect( model.getCoverageEnabled() ).toBeFalse();
			} );

			it(
				title = "detects the lucee-coverage recorder on Lucee when it is loaded",
				body  = function(){
					var model = new system.coverage.CoverageService( { "enabled" : true } );
					// The component path differs between engines, the name does not
					expect( listLast( getMetadata( model.getCoverageGenerator() ).name, "." ) ).toBe(
						"CoverageGeneratorLuceeCoverage"
					);
					expect( model.getCoverageEnabled() ).toBeTrue();
				},
				// FusionReactor comes first when both are there
				skip = !server.keyExists( "lucee" ) || !new system.coverage.data.CoverageGeneratorLuceeCoverage().isProviderAvailable() || new system.coverage.data.CoverageGeneratorFusionReactor().isProviderAvailable()
			);

			describe( "enabled coverage, disabled coverage batching", function(){
				beforeEach( function(){
					if ( structKeyExists( variables, "model" ) ) {
						structDelete( variables, "model" );
					}
					variables.model = prepareMock(
						new system.coverage.CoverageService( { "enabled" : true, "isBatched" : false } )
					);
					variables.mockReporter = createEmptyMock( "system.coverage.CoverageReporter" );
					model.$( "loadCoverageReporter", mockReporter );
					mockReporter.$( "processCoverageReport" );
				} );
				it( "processCoverage - will not batch coverage unless enabled", function(){
					var mockResult  = createMock( "testbox.system.TestResult" );
					var mockTestbox = createMock( "testbox.system.TestBox" );

					variables.model.processCoverage( mockResult, mockTestbox );
					expect( mockReporter.$never( "processCoverageReport" ) ).toBeTrue();
				} );
			} );
		} );
	}

}
