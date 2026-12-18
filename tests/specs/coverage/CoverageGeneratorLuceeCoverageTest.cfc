/**
 * This tests the lucee-coverage provider. It needs Lucee started with the lucee-coverage
 * bundle's execution log on, so the specs that need it skip elsewhere.
 */
component extends="testbox.system.BaseSpec" {

	function run(){
		var available = new system.coverage.data.CoverageGeneratorLuceeCoverage().isProviderAvailable();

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
				skip = !available
			);

			it(
				title = "reports which arm of a decision ran",
				body  = function(){
					var model   = new system.coverage.data.CoverageGeneratorLuceeCoverage();
					var fixture = expandPath( "/tests/resources/coverage/LuceeCoverage.cfm" );
					model.isProviderAvailable();

					model.beginCapture();
					include "/tests/resources/coverage/LuceeCoverage.cfm";
					model.endCapture( true );
					model.getLineMetricsMap( fixture );
					var decisions = model.getBranchDecisions( fixture );
					model.endCapture();

					expect( decisions ).toHaveLength( 1 );
					expect( decisions[ 1 ].kind ).toBe( "if" );
					expect( decisions[ 1 ].arms[ 1 ].hits ).toBeGT( 0, "the then arm ran" );
					expect( decisions[ 1 ].arms[ 2 ].hits ).toBe( 0, "the else arm did not run" );
				},
				skip = !available || !new system.coverage.data.CoverageGeneratorLuceeCoverage().supportsBranchCoverage()
			);
		} );
	}

}
