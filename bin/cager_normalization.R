#' Normalization
#'
#' @param ce annotated CAGEexp object
#' @param rangeMin range min within which the slope is calculated
#' @param rangeMax range max within which the slope is calculated
#' @param method method of normalizing tag counts
#' @param t_norm total number of tags
#' @param user_alpha alpha value provided by the user (the slope of the reference power-law distribution taken
#'   with the opposite sign, so a positive number), used instead of the one fitted from the data. NULL or NA when
#'   the user gave none: alpha is then fitted from the data and no user value enters any calculation.
#' @return ce normalized CAGEexp object
#' @examples
#' cager_normalization(
#' ce,
#' rangeMin=10,
#' rangeMax=10000,
#' method="powerLaw",
#' t_norm=1*10^6,
#' user_alpha=NULL)

cager_normalization <- function(
    ce,
    rangeMin,
    rangeMax,
    method,
    t_norm,
    user_alpha){

    if (method == "powerLaw"){
        revcum_plots <- CAGEr::plotReverseCumulatives(
            object = ce,
            values = "raw",
            fitInRange = c(rangeMin, rangeMax))

        save_plot(
            "reverse_cumulative_plot.pdf",
            revcum_plots)

        # Alpha comes from the user when --alpha was given, and from the data otherwise:
        # CAGEr fits a power law to each sample and takes the median of the fitted slopes
        # as the reference slope, which is alpha with the opposite sign.
        user_alpha_given <- !is.null(user_alpha) && !is.na(user_alpha)
        if (user_alpha_given){
            slope_to_calc = as.numeric(user_alpha)
            message("; alpha given by the user (--alpha): ", slope_to_calc)
        } else{
            slope_to_calc = -revcum_plots@meta$reference.slope
            message(
                "; no alpha given (--alpha), so it is fitted from the data: ",
                "the median of the per-sample fitted alphas is ", slope_to_calc)
        }
        # Alpha, whether fitted from the data or provided by the user, is never
        # allowed to be less than 1.05: a smaller value is replaced by 1.05.
        # (CAGEr already applies this floor to the fitted value; applying it
        # here as well makes the rule hold for the user-provided value too.)
        min_alpha <- 1.05
        if (slope_to_calc < min_alpha) {
            message(
                "; alpha = ", slope_to_calc, " is below the minimum of ",
                min_alpha, "; using ", min_alpha, " instead.")
            slope_to_calc <- min_alpha
        }
        message("; alpha used for power-law normalization: ", slope_to_calc)
    } else if (method == "simpleTpm" | method == "none") {
        # No power law is fitted for these methods, so the reverse-cumulative plot
        # of the raw tag counts is drawn without a fitting range and without a
        # reference distribution (fitInRange = NULL). The report reads this plot
        # for every method.
        revcum_plots <- CAGEr::plotReverseCumulatives(
            object = ce,
            values = "raw",
            fitInRange = NULL)

        save_plot(
            "reverse_cumulative_plot.pdf",
            revcum_plots)

        # these parameters ignored for these methods
        slope_to_calc = 0
        t_norm = 0
        rangeMin = 0
        rangeMax = 0
    } else {
        stop("Invalid normalization method. Choose either 'powerLaw', 'simpleTpm', or 'none'.")
    }

    ce <- CAGEr::normalizeTagCount(
        ce,
        method = method,
        fitInRange = c(rangeMin, rangeMax),
        alpha = slope_to_calc,
        T = t_norm)

    if (method == "powerLaw"){
        # The reverse-cumulative plot above is built on the raw tag counts. Here
        # we build the equivalent plot on the power-law-normalised counts using
        # the object right after normalizeTagCount. It shows how well the
        # normalisation aligned the samples' distributions, i.e. how much of the
        # technical (sequencing-depth) variation between samples was removed.
        revcum_norm_plots <- CAGEr::plotReverseCumulatives(
            object = ce,
            values = "normalized",
            fitInRange = c(rangeMin, rangeMax))

        save_plot(
            "reverse_cumulative_normalized_plot.pdf",
            revcum_norm_plots)
    } else if (method == "simpleTpm") {
        # The same plot on the tags-per-million values, again without a fit.
        # With method "none" the normalised values are the raw tag counts, so the
        # plot would repeat the one above and is not written.
        revcum_norm_plots <- CAGEr::plotReverseCumulatives(
            object = ce,
            values = "normalized",
            fitInRange = NULL)

        save_plot(
            "reverse_cumulative_normalized_plot.pdf",
            revcum_norm_plots)
    }

    return(ce)
}
