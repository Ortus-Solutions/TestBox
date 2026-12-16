<script>
(function () {
	var root = document.documentElement
	var KEY = "testbox-theme"

	// Theme switch: system, light or dark, remembered with the same key the HTML reporters use
	function applyTheme( mode ) {
		var dark = mode === "dark" || ( mode === "system" && matchMedia( "(prefers-color-scheme: dark)" ).matches )
		root.setAttribute( "data-bs-theme", dark ? "dark" : "light" )
		document.querySelectorAll( ".tb-theme .btn" ).forEach( function ( b ) {
			b.setAttribute( "aria-pressed", b.dataset.t === mode )
		} )
	}
	document.querySelectorAll( ".tb-theme .btn" ).forEach( function ( b ) {
		b.addEventListener( "click", function () {
			try { localStorage.setItem( KEY, b.dataset.t ) } catch ( e ) {}
			applyTheme( b.dataset.t )
		} )
	} )
	var saved = "system"
	try { saved = localStorage.getItem( KEY ) || "system" } catch ( e ) {}
	applyTheme( saved )

	var q = document.getElementById( "cv-q" )
	if ( !q ) return

	// Folder rows fold their files
	document.querySelectorAll( ".cv-folder" ).forEach( function ( row ) {
		row.addEventListener( "click", function () {
			var g = row.closest( ".cv-group" )
			g.dataset.open = g.dataset.open === "1" ? "0" : "1"
		} )
	} )
	function setAll( open ) {
		document.querySelectorAll( ".cv-group" ).forEach( function ( g ) { g.dataset.open = open ? "1" : "0" } )
	}
	document.getElementById( "cv-expand" ).addEventListener( "click", function () { setAll( true ) } )
	document.getElementById( "cv-collapse" ).addEventListener( "click", function () { setAll( false ) } )

	// Text and level filters
	var level = "all"
	function filter() {
		var term = q.value.toLowerCase()
		document.querySelectorAll( ".cv-file" ).forEach( function ( r ) {
			var show = r.dataset.name.indexOf( term ) > -1 && ( level === "all" || r.dataset.tone === level )
			r.style.display = show ? "" : "none"
		} )
		document.querySelectorAll( ".cv-group" ).forEach( function ( g ) {
			var any = g.querySelector( ".cv-file:not([style*='none'])" )
			g.style.display = any || ( !term && level === "all" ) ? "" : "none"
		} )
	}
	q.addEventListener( "input", filter )
	document.querySelectorAll( "#cv-levels .btn" ).forEach( function ( b ) {
		b.addEventListener( "click", function () {
			document.querySelectorAll( "#cv-levels .btn" ).forEach( function ( x ) { x.classList.remove( "active" ) } )
			b.classList.add( "active" )
			level = b.dataset.f
			filter()
		} )
	} )
	document.addEventListener( "keydown", function ( e ) {
		if ( e.key === "/" && document.activeElement !== q ) {
			e.preventDefault()
			q.focus()
		}
	} )
})()
</script>
