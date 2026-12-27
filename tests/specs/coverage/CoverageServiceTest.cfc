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
			describe( "enabled coverage, enabled coverage batching", function(){
				it( "processCoverage - writes the report files with every batch so far", function(){
					var folder = getTempDirectory() & createUUID() & "/";
					directoryCreate( folder );
					var model = prepareMock( new system.coverage.CoverageService( { "enabled" : false } ) );
					model.$property(
						propertyName  = "coverageEnabled",
						propertyScope = "variables",
						mock          = true
					);
					model.$property(
						propertyName  = "coverageOptions",
						propertyScope = "variables",
						mock          = {
							"isBatched"     : true,
							"pathToCapture" : "/src/",
							"sonarQube"     : { "XMLOutputPath" : folder & "reports/sonar.xml" },
							"cobertura"     : { "XMLOutputPath" : folder & "reports/cobertura.xml" },
							"lcov"          : { "outputPath" : folder & "reports/lcov.info" },
							"browser"       : { "outputDir" : "" }
						}
					);
					model.$property(
						propertyName  = "coverageGenerator",
						propertyScope = "variables",
						mock          = new system.coverage.data.CoverageGenerator()
					);
					model.$property(
						propertyName  = "coverageReporter",
						propertyScope = "variables",
						mock          = new system.coverage.CoverageReporter( { outputDir : folder, isBatched : true } )
					);
					model.$( "generateCoverageData" ).$results( getBatch( 3 ), getBatch( 4 ) );
					var mockTestbox = createMock( "testbox.system.TestBox" );

					model.processCoverage( createMock( "testbox.system.TestResult" ), mockTestbox );
					model.processCoverage( createMock( "testbox.system.TestResult" ), mockTestbox );

					var lcov = fileRead( folder & "reports/lcov.info" );
					expect( lcov ).toInclude( "DA:3,1" );
					expect( lcov ).toInclude( "DA:4,1" );

					var sonar = xmlSearch(
						xmlParse( fileRead( folder & "reports/sonar.xml" ) ),
						"//lineToCover[@covered='true']"
					);
					expect( sonar ).toHaveLength( 2 );

					var cobertura = xmlSearch(
						xmlParse( fileRead( folder & "reports/cobertura.xml" ) ),
						"//class/lines/line[@hits='1']"
					);
					expect( cobertura ).toHaveLength( 2 );

					directoryDelete( folder, true );
				} );
			} );

			describe( "batched runs with the reporter of the service", function(){
				beforeEach( function(){
					variables.batchRoot = replace( getTempDirectory(), "\", "/", "all" ) & "/" & createUUID() & "/";
					variables.sourceDir = variables.batchRoot & "src/";
					variables.batchId   = createUUID();
					variables.dataDirs  = {};
					directoryCreate( variables.sourceDir );
					for ( var fileName in [ "Calc.cfc", "Other.cfc" ] ) {
						fileWrite( variables.sourceDir & fileName, repeatString( "x = 1;" & chr( 10 ), 5 ) );
					}
				} );

				afterEach( function(){
					directoryDelete( variables.batchRoot, true );
					for ( var dataDir in variables.dataDirs ) {
						if ( directoryExists( dataDir ) ) {
							directoryDelete( dataDir, true );
						}
					}
				} );

				it( "merges the lines of every batch and sums their hits", function(){
					runBatch( getBatchRows( { "Calc.cfc" : { "3" : 2, "4" : 0 } } ) );
					var data = runBatch( getBatchRows( { "Calc.cfc" : { "3" : 3, "4" : 1, "5" : 0 } } ) );

					expectRow(
						data.qryData,
						"Calc.cfc",
						{ "3" : 5, "4" : 1, "5" : 0 }
					);
					expect( data.stats.totalCoveredLines ).toBe( 2 );
					expect( data.stats.totalExecutableLines ).toBe( 3 );
				} );

				it( "gives a file without line data in the first batch the lines of the later ones", function(){
					// A file the provider had no data for counts every line as executable
					runBatch( getBatchRows( { "Calc.cfc" : {} } ) );
					var data = runBatch( getBatchRows( { "Calc.cfc" : { "3" : 1, "4" : 0 } } ) );

					expectRow( data.qryData, "Calc.cfc", { "3" : 1, "4" : 0 } );

					// And a later batch without data does not take them away
					data = runBatch( getBatchRows( { "Calc.cfc" : {} } ) );
					expectRow( data.qryData, "Calc.cfc", { "3" : 1, "4" : 0 } );
				} );

				it( "keeps the files that only an earlier batch measured", function(){
					runBatch( getBatchRows( { "Other.cfc" : { "1" : 1 } } ) );
					var data = runBatch( getBatchRows( { "Calc.cfc" : { "3" : 1 } } ) );

					expect( data.qryData.recordCount ).toBe( 2 );
					expectRow( data.qryData, "Other.cfc", { "1" : 1 } );
				} );

				it( "keeps the earlier batches when the code browser is generated, from a first run without output folder", function(){
					var outputDir = variables.batchRoot & "not/there/yet/";
					var options   = { "browser" : { "outputDir" : outputDir } };

					runBatch( getBatchRows( { "Calc.cfc" : { "3" : 1, "4" : 0 } } ), options );
					// The real generation, which deletes the output folder, without file pages
					var noFiles = getBatchRows( {} );
					new system.coverage.browser.CodeBrowser( {} ).generateBrowser(
						noFiles,
						new system.coverage.stats.CoverageStats().generateStats( noFiles ),
						outputDir
					);
					var data = runBatch( getBatchRows( { "Calc.cfc" : { "3" : 0, "4" : 1 } } ), options );

					expectRow( data.qryData, "Calc.cfc", { "3" : 1, "4" : 1 } );
				} );

				it( "starts clean with a new batchId", function(){
					runBatch( getBatchRows( { "Calc.cfc" : { "3" : 1, "4" : 0 } } ) );

					var data = runBatch(
						getBatchRows( { "Calc.cfc" : { "3" : 0, "4" : 1 } } ),
						{ "batchId" : createUUID() }
					);

					expectRow( data.qryData, "Calc.cfc", { "3" : 0, "4" : 1 } );
				} );

				it( "keeps the batches of two runs apart when they are interleaved", function(){
					var other = { "batchId" : createUUID() };
					// The runners pass the URL values, which are strings
					var mine  = { "isBatched" : "true" };

					runBatch( getBatchRows( { "Calc.cfc" : { "3" : 1, "4" : 0, "5" : 0 } } ), mine );
					runBatch( getBatchRows( { "Calc.cfc" : { "3" : 0, "4" : 7, "5" : 0 } } ), other );
					var first  = runBatch( getBatchRows( { "Calc.cfc" : { "3" : 1, "4" : 0, "5" : 0 } } ), mine );
					var second = runBatch( getBatchRows( { "Calc.cfc" : { "3" : 0, "4" : 0, "5" : 1 } } ), other );

					expectRow(
						first.qryData,
						"Calc.cfc",
						{ "3" : 2, "4" : 0, "5" : 0 }
					);
					expectRow(
						second.qryData,
						"Calc.cfc",
						{ "3" : 0, "4" : 7, "5" : 1 }
					);
				} );

				it( "deletes the data of the run after its last batch, once the reports hold every batch", function(){
					var other = { "batchId" : createUUID() };
					runBatch( getBatchRows( { "Calc.cfc" : { "3" : 7, "4" : 0 } } ), other );
					var otherFile = variables.lastReportFile;

					runBatch( getBatchRows( { "Calc.cfc" : { "3" : 1, "4" : 0 } } ) );
					// Without the flag the data stays
					expect( fileExists( variables.lastReportFile ) ).toBeTrue();

					var lcovFile = variables.batchRoot & "lcov.info";
					var data     = runBatch(
						getBatchRows( { "Calc.cfc" : { "3" : 0, "4" : 1 } } ),
						// The runners pass the URL values, which are strings
						{
							"cleanAfter" : "true",
							"lcov"       : { "outputPath" : lcovFile }
						}
					);

					expectRow( data.qryData, "Calc.cfc", { "3" : 1, "4" : 1 } );
					expect( fileRead( lcovFile ) ).toInclude( "DA:3,1" ).toInclude( "DA:4,1" );
					expect( directoryExists( getDirectoryFromPath( variables.lastReportFile ) ) ).toBeFalse();
					expect( fileExists( otherFile ) ).toBeTrue();
				} );

				it( "keeps the data when the reports of the last batch fail, so that it can be retried", function(){
					runBatch( getBatchRows( { "Calc.cfc" : { "3" : 1, "4" : 0 } } ) );

					// A folder where the LCOV file should go makes writing it fail
					expect( function(){
						runBatch(
							getBatchRows( { "Calc.cfc" : { "3" : 2, "4" : 1 } } ),
							{
								"cleanAfter" : true,
								"lcov"       : { "outputPath" : variables.batchRoot & "src" }
							}
						);
					} ).toThrow();
					expect( fileExists( variables.lastReportFile ) ).toBeTrue();

					var data = runBatch(
						getBatchRows( { "Calc.cfc" : { "3" : 2, "4" : 1 } } ),
						{ "cleanAfter" : true }
					);
					// The batch that failed is counted once
					expectRow( data.qryData, "Calc.cfc", { "3" : 3, "4" : 1 } );
					expect( fileExists( variables.lastReportFile ) ).toBeFalse();
				} );

				it( "merges and saves nothing without a batchId", function(){
					var noId = { "batchId" : "" };

					runBatch( getBatchRows( { "Calc.cfc" : { "3" : 1, "4" : 0 } } ), noId );
					var data = runBatch( getBatchRows( { "Calc.cfc" : { "3" : 0, "4" : 1 } } ), noId );

					expectRow( data.qryData, "Calc.cfc", { "3" : 0, "4" : 1 } );
					expect( fileExists( variables.lastReportFile ) ).toBeFalse();
				} );

				it( "never puts the batchId itself in the path of its data", function(){
					runBatch( getBatchRows( { "Calc.cfc" : { "3" : 1 } } ), { "batchId" : "../../escaped" } );

					expect( variables.lastReportFile ).notToInclude( "escaped" );
					expect( variables.lastReportFile ).notToInclude( ".." );
					expect( fileExists( variables.lastReportFile ) ).toBeTrue();
				} );
			} );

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

	/**
	 * Run one batch as a runner request does: a new service with its own reporter. The coverage capture is faked, and the
	 * code browser is left to the spec that needs it.
	 */
	private struct function runBatch( required query batch, struct options = {} ){
		var generator = prepareMock( new system.coverage.data.CoverageGenerator() );
		generator.$( "configure", true ).$( "generateData", arguments.batch );

		var settings = {
			"enabled"       : true,
			"isBatched"     : true,
			"batchId"       : variables.batchId,
			"pathToCapture" : variables.sourceDir
		};
		structAppend( settings, duplicate( arguments.options ), true );

		var service = createMock( "system.coverage.CoverageService" );
		service.$( "loadCoverageGenerator", generator ).$( "processCodeBrowser", "" );
		service.init( settings );
		variables.lastReportFile                                               = service.$getProperty( "coverageReporter" ).getCoverageReportFile();
		variables.dataDirs[ getDirectoryFromPath( variables.lastReportFile ) ] = true;

		var results = new testbox.system.TestResult();
		service.beginCapture();
		service.processCoverage( results, createMock( "testbox.system.TestBox" ) );

		return results.getCoverageData();
	}

	/**
	 * The coverage data of one batch, from the hits by line of each file. A file without lines is one without any data.
	 */
	private query function getBatchRows( required struct files ){
		var data = queryNew(
			"filePath,relativeFilePath,filePathHash,numLines,numCoveredLines,numExecutableLines,percCoverage,lineData,compileError",
			"varchar,varchar,varchar,integer,integer,integer,decimal,object,varchar"
		);
		for ( var fileName in arguments.files ) {
			var lineData = createObject( "java", "java.util.LinkedHashMap" ).init();
			var covered  = 0;
			for ( var line in arguments.files[ fileName ] ) {
				lineData[ javacast( "int", line ) ] = arguments.files[ fileName ][ line ];
				covered += arguments.files[ fileName ][ line ] > 0 ? 1 : 0;
			}
			var executable = structCount( arguments.files[ fileName ] );
			var values     = {
				filePath           : variables.sourceDir & fileName,
				relativeFilePath   : fileName,
				filePathHash       : hash( fileName ),
				numLines           : 5,
				numCoveredLines    : covered,
				numExecutableLines : executable ? executable : 5,
				percCoverage       : executable ? covered / executable : 0,
				compileError       : ""
			};
			queryAddRow( data );
			for ( var column in values ) {
				querySetCell( data, column, values[ column ] );
			}
			data[ "lineData" ][ data.recordCount ] = lineData;
		}
		return data;
	}

	/**
	 * Expect the lines of a file, and the counts that follow from them
	 */
	private void function expectRow(
		required query data,
		required string fileName,
		required struct lines
	){
		var found   = {};
		var covered = 0;
		for ( var line in arguments.lines ) {
			covered += arguments.lines[ line ] > 0 ? 1 : 0;
		}
		for ( var row in arguments.data ) {
			if ( row.relativeFilePath == arguments.fileName ) {
				found = row;
			}
		}

		expect( found ).toHaveKey( "lineData" );
		expect( structCount( found.lineData ) ).toBe( structCount( arguments.lines ) );
		for ( var line in arguments.lines ) {
			expect( val( found.lineData[ line ] ) ).toBe( arguments.lines[ line ], "hits of line #line#" );
		}
		expect( found.numCoveredLines ).toBe( covered );
		expect( found.numExecutableLines ).toBe( structCount( arguments.lines ) );
		expect( found.percCoverage ).toBeCloseTo( covered / structCount( arguments.lines ), 0.001 );
	}

	/**
	 * The coverage data of one batch over one file of two lines, of which only {@code ran} ran
	 */
	private query function getBatch( required numeric ran ){
		var data = queryNew(
			"filePath,relativeFilePath,filePathHash,numLines,numCoveredLines,numExecutableLines,percCoverage,lineData,compileError",
			"varchar,varchar,varchar,integer,integer,integer,decimal,object,varchar"
		);
		var lineData                     = createObject( "java", "java.util.LinkedHashMap" ).init();
		lineData[ javacast( "int", 3 ) ] = arguments.ran == 3 ? 1 : 0;
		lineData[ javacast( "int", 4 ) ] = arguments.ran == 4 ? 1 : 0;

		var values = {
			filePath           : "/src/Calc.cfc",
			relativeFilePath   : "Calc.cfc",
			filePathHash       : hash( "Calc.cfc" ),
			numLines           : 5,
			numCoveredLines    : 1,
			numExecutableLines : 2,
			percCoverage       : 0.5,
			compileError       : ""
		};
		queryAddRow( data );
		for ( var column in values ) {
			querySetCell( data, column, values[ column ] );
		}
		data[ "lineData" ][ 1 ] = lineData;
		return data;
	}

}
