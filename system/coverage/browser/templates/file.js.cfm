<script>
(function () {
	var box = document.getElementById( "cv-code" )
	var hits = {}
	CV.hits.forEach( function ( p ) { hits[ p[ 0 ] ] = p[ 1 ] } )
	var branches = {}
	CV.branches.forEach( function ( b ) { branches[ b[ 0 ] ] = b } )
	// Inline, only the decisions that have an arm that never ran: a few groups, then a "+N more" that opens the details
	var MAX_INLINE = 2
	var grammar = Prism.languages[ CV.lang ] || Prism.languages.clike
	var esc = Prism.util.encode

	// Highlight the whole file once so strings and block comments keep their color across
	// lines, then cut the token stream into one html string per line.
	var lines = [ "" ]
	function emit( text, classes ) {
		text.split( "\n" ).forEach( function ( part, i ) {
			if ( i > 0 ) lines.push( "" )
			if ( !part.length ) return
			var html = esc( part ).replace( /\t/g, "    " )
			lines[ lines.length - 1 ] += classes ? '<span class="token ' + classes + '">' + html + "</span>" : html
		} )
	}
	function walk( tokens, inherited ) {
		tokens.forEach( function ( t ) {
			if ( typeof t === "string" ) return emit( t, inherited )
			var cls = ( inherited ? inherited + " " : "" ) + t.type + ( t.alias ? " " + [].concat( t.alias ).join( " " ) : "" )
			if ( Array.isArray( t.content ) ) walk( t.content, cls )
			else if ( typeof t.content === "string" ) emit( t.content, cls )
			else walk( [ t.content ], cls )
		} )
	}
	walk( Prism.tokenize( CV.source.join( "\n" ), grammar ), "" )

	var allBranches = false
	// How a kind of decision is written: the operator for the ones inside an expression
	var KIND = { and : "&&", or : "||", elvis : "?:", ternary : "? :" }
	function kindName( k ) { return KIND[ k ] || k }
	// A chip per arm; the hit count is only shown in the details
	function chip( label, hits, withCount ) {
		return '<span class="arm ' + ( hits ? "ok" : "no" ) + '">' + esc( label + ( withCount ? " " + hits + "x" : "" ) ) + "</span>"
	}
	// The decisions of a line: [ kind, reached, [ [ label, hits ], ... ] ]. A provider that sent none gets one per kind.
	function decisionsOf( b ) {
		if ( b[ 4 ] ) return b[ 4 ]
		var byKind = {}, list = []
		b[ 3 ].forEach( function ( a ) {
			if ( !byKind[ a[ 0 ] ] ) { byKind[ a[ 0 ] ] = [ a[ 0 ], -1, [] ]; list.push( byKind[ a[ 0 ] ] ) }
			byKind[ a[ 0 ] ][ 2 ].push( [ a[ 1 ], a[ 2 ] ] )
		} )
		return list
	}
	// The decision's name, then what never ran. A decision nothing reached has no arm to blame: it says so once.
	function inlineGroup( d ) {
		if ( d[ 3 ] && d[ 3 ].length ) return ""
		var missed = d[ 2 ].filter( function ( a ) { return !a[ 1 ] } )
		if ( !missed.length ) return ""
		var what = d[ 1 ] === 0 ? '<span class="arm no">not reached</span>' : missed.map( function ( a ) { return chip( a[ 0 ], 0, false ) } ).join( "" )
		return '<span class="dec"><b>' + esc( kindName( d[ 0 ] ) ) + "</b>" + what + "</span>"
	}
	// The details: a row per decision with every arm, what never ran first
	function detailRow( d ) {
		var arms = d[ 2 ].slice().sort( function ( x, y ) { return ( x[ 1 ] > 0 ) - ( y[ 1 ] > 0 ) } )
		var note = d[ 1 ] >= 0 ? '<small>reached ' + d[ 1 ] + "x</small>" : ""
		return '<div class="cv-dec"><b>' + esc( kindName( d[ 0 ] ) ) + "</b>" + arms.map( function ( a ) { return chip( a[ 0 ], a[ 1 ], true ) } ).join( "" ) + note + "</div>"
	}

	// The decisions of each line that has some
	var ownDecisions = {}
	Object.keys( branches ).forEach( function ( n ) { ownDecisions[ n ] = decisionsOf( branches[ n ] ) } )

	var misses = []
	var at = -1
	function render() {
	var out = ""
	CV.source.forEach( function ( _, i ) {
		var n = i + 1
		var h = hits[ n ]
		var state = h === undefined ? "n" : ( h > 0 ? "hit" : "miss" )
		var decisions = ownDecisions[ n ]
		var badge = "<s></s>"
		var tail = "", panel = ""
		if ( decisions ) {
			var total = 0, covered = 0
			decisions.forEach( function ( d ) { d[ 2 ].forEach( function ( a ) { total++; if ( a[ 1 ] ) covered++ } ) } )
			var full = covered === total
			var b = [ n, covered, total ]
			badge = '<s class="cv-br ' + ( full ? "cv-br--full" : "cv-br--part" ) + '" data-arms="' + n + '" title="Show the branches of this line">' + b[ 1 ] + "/" + b[ 2 ] + "</s>"
			if ( !full ) state += " partial"
			var groups = decisions.map( inlineGroup ).filter( function ( g ) { return g } )
			tail += groups.slice( 0, MAX_INLINE ).join( "" )
			if ( groups.length > MAX_INLINE ) tail += '<button type="button" class="arm more" data-arms="' + n + '">+' + ( groups.length - MAX_INLINE ) + " more</button>"
			panel = '<div class="cv-arms" id="A' + n + '"' + ( allBranches ? "" : " hidden" ) + ">" + decisions.map( detailRow ).join( "" ) + "</div>"
		}
		out += '<div class="cv-l ' + state + '" id="L' + n + '"><i>' + n + "</i><u>" + ( h === undefined ? "" : h + "x" ) + "</u>" + badge + "<code>" + ( lines[ i ] || " " ) + tail + "</code></div>" + panel
	} )
	box.innerHTML = out
	misses = [].slice.call( document.querySelectorAll( ".cv-l.miss" ) )
	at = -1
	}
	render()

	// Click the n/m badge or a "+N more" chip to list every arm of the decision under its line
	box.addEventListener( "click", function ( e ) {
		var t = e.target.closest( "[data-arms]" )
		if ( !t ) return
		var panel = document.getElementById( "A" + t.getAttribute( "data-arms" ) )
		if ( panel ) panel.hidden = !panel.hidden
	} )
	// Switch between "only what never ran" and "every arm" at the end of the decision lines
	var toggle = document.getElementById( "cv-branches" )
	if ( toggle ) toggle.addEventListener( "click", function () {
		allBranches = !allBranches
		toggle.classList.toggle( "active", allBranches )
		toggle.setAttribute( "aria-pressed", allBranches )
		render()
	} )

	// Jump between the lines that never ran: button or the N key, shift+N goes back
	var next = document.getElementById( "cv-next" )
	function jump( step ) {
		if ( !misses.length ) return
		misses.forEach( function ( m ) { m.classList.remove( "focus" ) } )
		at = ( at + step + misses.length ) % misses.length
		misses[ at ].classList.add( "focus" )
		misses[ at ].scrollIntoView( { block: "center", behavior: "smooth" } )
		history.replaceState( null, "", "#" + misses[ at ].id )
	}
	if ( next ) next.addEventListener( "click", function () { jump( 1 ) } )
	document.addEventListener( "keydown", function ( e ) {
		if ( e.metaKey || e.ctrlKey || e.altKey ) return
		if ( e.key === "n" ) jump( 1 )
		if ( e.key === "N" ) jump( -1 )
	} )
	// A link to #L42 lands on that line
	var m = /^#L(\d+)$/.exec( location.hash )
	if ( m ) {
		var el = document.getElementById( "L" + m[ 1 ] )
		if ( el ) { el.classList.add( "focus" ); el.scrollIntoView( { block: "center" } ) }
	}
})()
</script>
