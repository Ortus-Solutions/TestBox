/**
 * This tests the CoverageReporter functionality in TestBox.
 */
component extends="testbox.system.BaseSpec" {

	function run(){
		describe( "CoverageReporter", function(){
			it( "can init", function(){
				expect( new system.coverage.CoverageReporter() ).toBeComponent();
			} );
			it( "will read options", function(){
				var model = new system.coverage.CoverageReporter( {} );

				expect( model.getReportOptions().isBatched ).toBeFalse();
			} );
			describe( "batching disabled", function(){
				it( "won't process coverage data if batching disabled", function(){
					var model = prepareMock( new system.coverage.CoverageReporter( {} ) );
					model.$( "aggregateCoverageData" );

					model.processCoverageReport( queryNew( "filePath,numCoveredLines,lineData" ) );

					expect( model.$never( "aggregateCoverageData" ) ).toBeTrue(
						"shouldn't execute the aggregateCoverageData() method"
					);
				} );
			} );
			describe( "batching enabled", function(){
				it( "beginCoverageReport - deletes old JSON report if exists", function(){
					var opts  = { outputDir : expandPath( "./" ), isBatched : true };
					var model = prepareMock( new system.coverage.CoverageReporter( opts ) );

					// debug( model.getCoverageReportFile() );
					fileWrite( model.getCoverageReportFile(), serializeJSON( {} ) );


					expect( fileExists( model.getCoverageReportFile() ) ).toBeTrue();
					model.beginCoverageReport();

					expect( fileExists( model.getCoverageReportFile() ) ).toBeFalse();
				} );
			} );
			describe( "code coverage processing", function(){
				it( "processCoverageReport - merges coverage data", function(){
					var opts  = { outputDir : expandPath( "./" ), isBatched : true };
					var model = prepareMock( new system.coverage.CoverageReporter( opts ) );
					model.beginCoverageReport();

					// test initial report run
					model.processCoverageReport( getDummyCodeCoverage() );
					expect( fileExists( model.getCoverageReportFile() ) ).toBeTrue(
						"should create .json report file"
					);

					var initialResult = fileRead( model.getCoverageReportFile() );
					expect( initialResult ).toBeJSON();

					model.processCoverageReport( getDummyCodeCoverage() );
					var finalResult = fileRead( model.getCoverageReportFile() );
					expect( finalResult ).toBeJSON();

					expect( structKeyArray( deserializeJSON( finalResult ) ) ).toHaveLength(
						arrayLen( structKeyArray( deserializeJSON( initialResult ) ) ),
						"should merge NOT duplicate coverage data"
					);
				} );
				it( "processCoverageReport - keeps COVERED line data from both old and new", function(){
					var opts  = { outputDir : expandPath( "./" ), isBatched : true };
					var model = prepareMock( new system.coverage.CoverageReporter( opts ) );
					model.beginCoverageReport();

					// test initial report run
					var dummyData = getDummyCodeCoverage();

					// fake some code coverage
					var rowIndex                        = 1 // get row index
					dummyData[ "lineData" ][ rowIndex ] = { "1" : 1, "2" : "0" };

					// save to report JSON file
					model.processCoverageReport( dummyData );

					// now fake the ABSENCE of code coverage
					dummyData[ "lineData" ][ rowIndex ] = { "1" : 0, "2" : "1" };
					var resultQry                       = model.processCoverageReport( dummyData );
					var lineCoverage                    = resultQry
						.filter( function( row ){
							return row[ "relativeFilePath" ] == "CoverageReporterTest.cfc";
						} )
						.reduce( function( agg, row ){
							agg.append( row );
							return agg;
						}, [] )
						.first();

					debug( lineCoverage );

					var firstLineCoverage  = lineCoverage.lineData[ 1 ];
					var secondLineCoverage = lineCoverage.lineData[ 2 ];

					expect( firstLineCoverage ).toBe( 1, "should retain knowledge of previously covered code" );
					expect( secondLineCoverage ).toBe( 1, "should retain knowledge of current coverage report" );
				} );

				it( "processCoverageReport - merges the branch arms of the batches", function(){
					var model  = batchedReporter();
					var first  = getBranchCoverage( thenHits = 2, elseHits = 0 );
					var second = getBranchCoverage( thenHits = 0, elseHits = 1 );

					model.processCoverageReport( first );
					var merged = model.processCoverageReport( second );

					expect( merged.recordCount ).toBe( 1 );
					expect( merged.numCoveredLines[ 1 ] ).toBe( 1 );
					expect( merged.numBranches[ 1 ] ).toBe( 2 );
					expect( merged.numCoveredBranches[ 1 ] ).toBe( 2 );
					expect( merged.branchData[ 1 ][ "3" ].arms[ 1 ].hits ).toBe( 2 );
					expect( merged.branchData[ 1 ][ "3" ].arms[ 2 ].hits ).toBe( 1 );
				} );

				it( "processCoverageReport - sums the hits of an arm that ran in both batches", function(){
					var model = batchedReporter();

					model.processCoverageReport( getBranchCoverage( thenHits = 1, elseHits = 0 ) );
					var merged = model.processCoverageReport( getBranchCoverage( thenHits = 3, elseHits = 0 ) );

					var line = merged.branchData[ 1 ][ "3" ];
					expect( line.arms[ 1 ].hits ).toBe( 4 );
					expect( line.covered ).toBe( 1 );
					expect( line.decisions[ 1 ].arms[ 1 ].hits ).toBe( 4 );
					expect( line.decisions[ 1 ].reached ).toBe( 2 );
				} );

				it( "processCoverageReport - gives a provider without branches empty branch data", function(){
					var model = batchedReporter();
					var rows  = function( path ){
						var data = queryNew(
							"filePath,relativeFilePath,filePathHash,numLines,numCoveredLines,numExecutableLines,percCoverage,lineData,compileError",
							"varchar,varchar,varchar,integer,integer,integer,decimal,object,varchar"
						);
						queryAddRow( data );
						querySetCell( data, "filePath", path );
						querySetCell( data, "relativeFilePath", path );
						querySetCell( data, "filePathHash", hash( path ) );
						querySetCell( data, "numLines", 2 );
						querySetCell( data, "numCoveredLines", 1 );
						querySetCell( data, "numExecutableLines", 1 );
						querySetCell( data, "percCoverage", 1 );
						data[ "lineData" ][ 1 ] = { "1" : 1 };
						return data;
					};

					// The path is this spec's own file: a row of an earlier batch is kept only while its file exists
					model.processCoverageReport( rows( getCurrentTemplatePath() ) );
					var merged = model.processCoverageReport( rows( "/src/B.cfc" ) );

					expect( merged.recordCount ).toBe( 2 );
					for ( var row in merged ) {
						expect( isStruct( row.branchData ) ).toBeTrue();
						expect( row.numBranches ).toBe( 0 );
					}
				} );

				it( "processCoverageReport - forgets that a file was left out once a later batch measures it", function(){
					var model = batchedReporter();
					var first = {
						notMeasured : { "/src/Calc.cfc" : [ { line : 1, reason : "not-instrumented" } ] },
						partial     : {}
					};
					var second = { notMeasured : {}, partial : {} };

					model.processCoverageReport( getBranchCoverage( thenHits = 0, elseHits = 0 ), first );
					model.processCoverageReport( getBranchCoverage( thenHits = 1, elseHits = 0 ), second );

					expect( second.notMeasured ).notToHaveKey( "/src/Calc.cfc" );
				} );

				it( "processCoverageReport - says when a partly run line was put together from two batches", function(){
					var model = batchedReporter();
					var entry = { line : 3, statements : 2, notRun : 1 };
					var last  = {
						notMeasured : {},
						partial     : { "/src/Calc.cfc" : [ duplicate( entry ) ] }
					};

					model.processCoverageReport(
						getBranchCoverage( thenHits = 1, elseHits = 0 ),
						{
							notMeasured : {},
							partial     : { "/src/Calc.cfc" : [ duplicate( entry ) ] }
						}
					);
					model.processCoverageReport( getBranchCoverage( thenHits = 0, elseHits = 1 ), last );

					expect( last.partial[ "/src/Calc.cfc" ][ 1 ].acrossBatches ).toBeTrue();
				} );

				it( "processCoverageReport - keeps a line that ran in either batch", function(){
					var model                                    = batchedReporter();
					var first                                    = getBranchCoverage( thenHits = 1, elseHits = 0 );
					var second                                   = getBranchCoverage( thenHits = 1, elseHits = 0 );
					// Line 3 only ran in the first batch, line 4 only in the second
					second.lineData[ 1 ][ javacast( "int", 3 ) ] = 0;
					second.lineData[ 1 ][ javacast( "int", 4 ) ] = 1;

					model.processCoverageReport( first );
					var merged = model.processCoverageReport( second );

					expect( merged.numCoveredLines[ 1 ] ).toBe( 2 );
				} );

				it( "processCoverageReport - keeps what every batch could not measure and ran only in part", function(){
					var model = batchedReporter();
					var path  = "/src/Calc.cfc";
					var first = {
						notMeasured : { "/src/Old.cfc" : [ { line : 1, reason : "stale-source" } ] },
						partial     : {
							"/src/Calc.cfc" : [
								{ line : 3, statements : 2, notRun : 1 },
								{ line : 4, statements : 2, notRun : 1 }
							]
						}
					};
					var second = { notMeasured : {}, partial : {} };

					model.processCoverageReport( getBranchCoverage( thenHits = 1, elseHits = 0 ), first );
					// The second batch runs the whole of line 3 and does not run line 4
					model.processCoverageReport( getBranchCoverage( thenHits = 1, elseHits = 0 ), second );

					expect( second.notMeasured ).toHaveKey( "/src/Old.cfc" );
					expect( second.partial[ path ] ).toHaveLength( 1 );
					expect( second.partial[ path ][ 1 ].line ).toBe( 4 );
				} );
			} );
		} );
	}

	function batchedReporter(){
		var folder = getTempDirectory() & createUUID() & "/";
		directoryCreate( folder );
		return new system.coverage.CoverageReporter( { outputDir : folder, isBatched : true } );
	}

	function getBranchCoverage( required numeric thenHits, required numeric elseHits ){
		var coverageQuery = queryNew(
			"filePath,relativeFilePath,filePathHash,numLines,numCoveredLines,numExecutableLines,percCoverage,lineData,compileError,numBranches,numCoveredBranches,branchData",
			"varchar,varchar,varchar,integer,integer,integer,decimal,object,varchar,integer,integer,object"
		);
		var lineData                     = createObject( "java", "java.util.LinkedHashMap" ).init();
		lineData[ javacast( "int", 3 ) ] = 1;
		lineData[ javacast( "int", 4 ) ] = 0;
		var arms                         = [
			{ kind : "if", label : "then", hits : arguments.thenHits },
			{ kind : "if", label : "else", hits : arguments.elseHits }
		];
		var covered = ( arguments.thenHits > 0 ? 1 : 0 ) + ( arguments.elseHits > 0 ? 1 : 0 );

		queryAddRow( coverageQuery );
		var values = {
			filePath           : "/src/Calc.cfc",
			relativeFilePath   : "Calc.cfc",
			filePathHash       : hash( "Calc.cfc" ),
			numLines           : 5,
			numCoveredLines    : 1,
			numExecutableLines : 2,
			percCoverage       : 0.5,
			compileError       : "",
			numBranches        : 2,
			numCoveredBranches : covered
		};
		for ( var column in values ) {
			querySetCell( coverageQuery, column, values[ column ] );
		}
		coverageQuery[ "lineData" ][ 1 ]   = lineData;
		coverageQuery[ "branchData" ][ 1 ] = {
			"3" : {
				total     : 2,
				covered   : covered,
				arms      : arms,
				decisions : [
					{
						kind    : "if",
						reached : 1,
						arms    : duplicate( arms ),
						spans   : []
					}
				]
			}
		};
		return coverageQuery;
	}

	function getDummyCodeCoverage(){
		var coverageQuery = queryNew(
			"filePath,relativeFilePath,filePathHash,numLines,numCoveredLines,numExecutableLines,percCoverage,lineData",
			"varchar,varchar,varchar,integer,integer,integer,decimal,object"
		);
		var path  = expandPath( "./" );
		var files = [
			"CoverageReporterTest.cfc",
			"CoverageServiceTest.cfc"
		];
		var rowN = 0;
		for ( var fileName in files ) {
			queryAddRow(
				coverageQuery,
				{
					filePath           : path & fileName,
					relativeFilePath   : fileName,
					numLines           : 3,
					numCoveredLines    : 0,
					numExecutableLines : 0,
					percCoverage       : 0,
					filePathHash       : hash( fileName ),
					lineData           : createObject( "java", "java.util.LinkedHashMap" ).init()
				}
			);
			qryData[ "lineData" ][ rowN ] = {};
			rowN++;
		}
		return coverageQuery;
	}

}
