/**
 * This tests the lucee-coverage provider. It needs Lucee started with the lucee-coverage
 * bundle's execution log on, so the specs that need it skip elsewhere.
 */
component extends="testbox.system.BaseSpec" {

	function run(){
		var available = new system.coverage.data.CoverageGeneratorLuceeCoverage().isProviderAvailable();

		// The specs that start and stop the recorder would wipe a capture that is running, this run's own for example
		var capturing = available && isRecording();

		describe( "CoverageGeneratorLuceeCoverage", function(){
			it( "can init", function(){
				expect( new system.coverage.data.CoverageGeneratorLuceeCoverage() ).toBeComponent();
			} );

			it(
				title = "is not available on an engine other than Lucee",
				body  = function(){
					expect( available ).toBeFalse();
				},
				skip = server.keyExists( "lucee" )
			);

			it(
				title = "reads the lines from the recorder's fileHits when it gives them",
				body  = function(){
					var model    = prepareMock( new system.coverage.data.CoverageGeneratorLuceeCoverage() );
					var hits     = createObject( "java", "java.util.LinkedHashMap" ).init();
					hits[ "5" ]  = 0;
					hits[ "3" ]  = 2;
					var recorder = createStub().$(
						"fileHits",
						{
							offsets      : {},
							lines        : hits,
							crc32        : "",
							instrumented : true
						}
					);
					model.$property(
						propertyName  = "recorder",
						propertyScope = "variables",
						mock          = recorder
					);

					makePublic( model, "recordedLines" );
					var lines = model.recordedLines( "/src/Calc.cfc" );

					expect( structKeyArray( lines ) ).toBe( [ 3, 5 ] );
					expect( lines[ 3 ] ).toBe( 2 );
					expect( lines[ 5 ] ).toBe( 0 );
				},
				skip = !server.keyExists( "lucee" )
			);

			it(
				title = "gives no lines when the recorder is too old to have fileHits().lines",
				body  = function(){
					var model = prepareMock( new system.coverage.data.CoverageGeneratorLuceeCoverage() );

					// An older recorder answers without the lines key, or has no fileHits at all
					for ( var answer in [ { offsets : {} }, "no fileHits" ] ) {
						var recorder = createStub();
						if ( isStruct( answer ) ) {
							recorder.$( "fileHits", answer );
						} else {
							recorder
								.$( "fileHits" )
								.$throws( type = "application", message = "no method fileHits" );
						}
						model.$property(
							propertyName  = "recorder",
							propertyScope = "variables",
							mock          = recorder
						);

						makePublic( model, "recordedLines" );
						expect( model.recordedLines( "/src/Calc.cfc" ) ).toBeEmpty();
					}
				},
				skip = !server.keyExists( "lucee" )
			);

			it(
				title = "finds nothing to cover only in a page the recorder instrumented",
				body  = function(){
					var model    = prepareMock( new system.coverage.data.CoverageGeneratorLuceeCoverage() );
					var recorder = createStub().$( "fileHits", { instrumented : true, lines : {} } );
					model.$property(
						propertyName  = "recorder",
						propertyScope = "variables",
						mock          = recorder
					);
					expect( model.hasExecutableCode( "/src/Empty.cfc" ) ).toBeFalse();

					recorder.$( "fileHits", { instrumented : false, lines : {} } );
					expect( model.hasExecutableCode( "/src/Late.cfc" ) ).toBeTrue();
				},
				skip = !server.keyExists( "lucee" )
			);

			it(
				title = "finds nothing to cover in an interface or an empty component, which the recorder cannot tell from a late page",
				body  = function(){
					var model = prepareMock( new system.coverage.data.CoverageGeneratorLuceeCoverage() );
					model.$property(
						propertyName  = "recorder",
						propertyScope = "variables",
						mock          = createStub().$( "fileHits", { instrumented : false, lines : {} } )
					);
					var resources = expandPath( "/tests/resources/coverage/" );

					expect( model.hasExecutableCode( resources & "AnInterface.cfc" ) ).toBeFalse();
					expect( model.hasExecutableCode( resources & "EmptyComponent.cfc" ) ).toBeFalse();
					expect( model.hasExecutableCode( resources & "EmptyFunctions.cfc" ) ).toBeFalse();
					expect( model.hasExecutableCode( resources & "OptionsGenerator.cfc" ) ).toBeTrue();
					expect( model.hasExecutableCode( resources & "LuceeCoverage.cfm" ) ).toBeTrue();
				},
				skip = !server.keyExists( "lucee" )
			);

			it(
				title = "records the lines of a template that ran and lists those that did not",
				body  = function(){
					var model   = new system.coverage.data.CoverageGeneratorLuceeCoverage();
					var fixture = expandPath( "/tests/resources/coverage/LuceeCoverage.cfm" );
					model.isProviderAvailable();

					model.beginCapture();
					include "/tests/resources/coverage/LuceeCoverage.cfm";
					model.endCapture( true );
					var lines = model.getLineMetricsMap( fixture );
					model.endCapture();

					// Line 6 is the branch that never runs, line 4 the one that does
					expect( lines[ 4 ] ).toBeGT( 0, "the branch that ran is covered" );
					expect( lines[ 6 ] ).toBe( 0, "the branch that did not run is executable and not covered" );
				},
				skip = !available || capturing
			);

			it(
				title = "says once why the recorder gives no figures for a file",
				body  = function(){
					var model    = prepareMock( new system.coverage.data.CoverageGeneratorLuceeCoverage() );
					var recorder = createStub();
					recorder.$( "fileHits" ).$throws( type = "application", message = "not under a mapping" );
					model.$property(
						propertyName  = "recorder",
						propertyScope = "variables",
						mock          = recorder
					);
					model.$( "warn" );
					makePublic( model, "recordedLines" );

					model.recordedLines( "/src/Calc.cfc" );
					model.recordedLines( "/src/Calc.cfc" );

					expect( model.$count( "warn" ) ).toBe( 1 );
					expect( model.$callLog().warn[ 1 ][ 1 ] ).toInclude( "not under a mapping" );
				},
				skip = !server.keyExists( "lucee" )
			);

			it(
				title = "starts recording again when asked to leave it on after a report",
				body  = function(){
					var model    = prepareMock( new system.coverage.data.CoverageGeneratorLuceeCoverage() );
					var recorder = createStub().$( "start" ).$( "stop" );
					model.$property(
						propertyName  = "recorder",
						propertyScope = "variables",
						mock          = recorder
					);
					model.$property(
						propertyName  = "stoppedForReport",
						propertyScope = "variables",
						mock          = true
					);

					model.endCapture( true );
					model.endCapture( true );

					expect( recorder.$count( "start" ) ).toBe( 1 );
					expect( recorder.$count( "stop" ) ).toBe( 0 );
				},
				skip = !server.keyExists( "lucee" )
			);
		} );
	}

	/**
	 * Whether the recorder counts what runs now: a template that runs twice counts twice.
	 */
	private boolean function isRecording(){
		var recorder = createObject( "java", "io.github.xdecock.luceecoverage.Coverage" );
		var fixture  = expandPath( "/tests/resources/coverage/LuceeCoverage.cfm" );
		var total    = function(){
			include "/tests/resources/coverage/LuceeCoverage.cfm";
			var lines = recorder.fileHits( fixture ).lines;
			var sum   = 0;
			for ( var line in lines ) {
				sum += lines[ line ];
			}
			return sum;
		};
		return total() < total();
	}

}
